#include "/lib/settings.glsl"
#include "/lib/common.glsl"

/*
const int colortex0Format = R11F_G11F_B10F;
*/

#ifdef BLOOM
// Bloom is read straight out of the mip chain: no extra blur passes at all.
const bool colortex0MipmapEnabled = true;
#endif

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
#ifdef DISTANT_HORIZONS
uniform sampler2D dhDepthTex0;
#endif

float skyMask(vec2 uv) {
    float s = step(1.0, texture2D(depthtex0, uv).r);
#ifdef DISTANT_HORIZONS
    float d = texture2D(dhDepthTex0, uv).r; // empty is 1.0 (forward Z) or 0.0 (reverse Z)
    s *= float(d >= 1.0 || d <= 0.0);
#endif
    return s;
}

varying vec2 texcoord;

#ifdef SHOW_FPS
uniform float fpsSmooth;   // smoothed in shaders.properties, costs nothing

float digitPixel(int d, vec2 p) {
    if (p.x < 0.0 || p.x >= 3.0 || p.y < 0.0 || p.y >= 5.0) return 0.0;
    float c = 0.0;
    if (d == 0) c = 31599.0;
    else if (d == 1) c = 11415.0;
    else if (d == 2) c = 29671.0;
    else if (d == 3) c = 29647.0;
    else if (d == 4) c = 23497.0;
    else if (d == 5) c = 31183.0;
    else if (d == 6) c = 31215.0;
    else if (d == 7) c = 29257.0;
    else if (d == 8) c = 31727.0;
    else if (d == 9) c = 31695.0;
    float idx = (4.0 - floor(p.y)) * 3.0 + (2.0 - floor(p.x));
    return mod(floor(c / exp2(idx)), 2.0);
}

// returns 1 where a digit pixel is, 0.5 for its dark outline, 0 elsewhere
float fpsText(vec2 fragPx) {
    int n = int(clamp(fpsSmooth + 0.5, 0.0, 999.0));
    int nd = n >= 100 ? 3 : (n >= 10 ? 2 : 1);
    float S = 3.0;                                    // screen pixels per font pixel
    float w = (float(nd) * 4.0 - 1.0) * S;
    vec2 origin = vec2(viewWidth - 8.0 - w, viewHeight - 8.0);  // top-right corner
    // everything outside the little number box exits here
    if (fragPx.x < origin.x - S - 1.0 || fragPx.x > origin.x + w + S + 1.0 ||
        fragPx.y > origin.y + S + 1.0 || fragPx.y < origin.y - 6.0 * S - 1.0) return 0.0;
    float best = 0.0;
    for (int oy = -1; oy <= 1; oy++) {
        for (int ox = -1; ox <= 1; ox++) {
            vec2 p = (vec2(fragPx.x - origin.x, origin.y - fragPx.y) + vec2(float(ox), float(oy)) * S) / S;
            int k = int(floor(p.x / 4.0));
            if (k < 0 || k >= nd) continue;
            int div = (nd - 1 - k) == 2 ? 100 : ((nd - 1 - k) == 1 ? 10 : 1);
            int d = (n / div) - (n / div / 10) * 10;
            float on = digitPixel(d, vec2(p.x - float(k) * 4.0, p.y));
            if (on > 0.5) best = max(best, (ox == 0 && oy == 0) ? 1.0 : 0.5);
        }
    }
    return best;
}
#endif

// Filmic tonemap after Timothy Lottes, "Advanced Techniques and Optimization of HDR Color
// Pipelines" (GDC 2016): soft shoulder, keeps colours natural instead of pushing them orange.
vec3 tonemapLottes(vec3 x) {
    const float a = 1.6;        // contrast
    const float d = 0.977;      // shoulder
    const float hdrMax = 8.0;   // white point
    const float midIn = 0.18;
    const float midOut = 0.267;
    float b = (-pow(midIn, a) + pow(hdrMax, a) * midOut) / ((pow(hdrMax, a * d) - pow(midIn, a * d)) * midOut);
    float c = (pow(hdrMax, a * d) * pow(midIn, a) - pow(hdrMax, a) * pow(midIn, a * d) * midOut)
            / ((pow(hdrMax, a * d) - pow(midIn, a * d)) * midOut);
    x = max(x, vec3(0.0));
    return clamp(pow(x, vec3(a)) / (pow(x, vec3(a * d)) * b + c), 0.0, 1.0);
}

float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec3 col = safeColor(texture2D(colortex0, texcoord).rgb);
#ifdef TAA
    // light sharpening to undo TAA softness
    vec2 spx = 1.0 / vec2(viewWidth, viewHeight);
    vec3 nb = texture2D(colortex0, texcoord + vec2(spx.x, 0.0), -8.0).rgb + texture2D(colortex0, texcoord - vec2(spx.x, 0.0), -8.0).rgb
            + texture2D(colortex0, texcoord + vec2(0.0, spx.y), -8.0).rgb + texture2D(colortex0, texcoord - vec2(0.0, spx.y), -8.0).rgb;
    col = max(col + (col - nb * 0.25) * TAA_SHARPEN, 0.0);
#endif
    float noise = ign(gl_FragCoord.xy);

#ifdef BLOOM
  #if BLOOM_QUALITY == 1
    vec2 px = 48.0 / vec2(viewWidth, viewHeight);
    vec3 b = texture2D(colortex0, texcoord, 2.5).rgb * 0.25
           + texture2D(colortex0, texcoord, 4.5).rgb * 0.35
           + (texture2D(colortex0, texcoord + px, 6.5).rgb
            + texture2D(colortex0, texcoord - px, 6.5).rgb
            + texture2D(colortex0, texcoord + vec2(px.x, -px.y), 6.5).rgb
            + texture2D(colortex0, texcoord - vec2(px.x, -px.y), 6.5).rgb) * 0.1;
  #else
    vec3 b = texture2D(colortex0, texcoord, 3.5).rgb * 0.45 + texture2D(colortex0, texcoord, 6.0).rgb * 0.55;
  #endif
    b = safeColor(b);
    b *= smoothstep(0.9, 2.5, luma(b));
    col += b * BLOOM_STRENGTH;
#endif

#if defined GODRAYS && defined OVERWORLD
    float day = dayAmount(sunElevation());
    if (day > 0.01 && isEyeInWater == 0) {
        vec4 sc = gbufferProjection * vec4(sunPosition, 1.0);
        if (sc.w > 0.0) {
            vec2 sp = sc.xy / sc.w * 0.5 + 0.5;
            vec2 delta = (sp - texcoord) / float(GODRAY_SAMPLES);
            vec2 uv = texcoord + delta * noise;
            float acc = 0.0;
            for (int i = 0; i < GODRAY_SAMPLES; i++) {
                acc += skyMask(clamp(uv, 0.0, 1.0));
                uv += delta;
            }
            acc /= float(GODRAY_SAMPLES);
            vec2 dd = (texcoord - sp) * vec2(viewWidth / viewHeight, 1.0);
            float fall = exp(-dot(dd, dd) * 3.0);
            float eyeSky = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);
            col += directLightColor() * acc * fall * GODRAY_STRENGTH * 0.12 * eyeSky * day;
        }
    }
#endif

#if defined SUN_GLARE && defined OVERWORLD
    // soft hazy glow around the sun, visibility from just 5 depth taps at the sun's position
    float dayG = dayAmount(sunElevation());
    if (dayG > 0.01 && isEyeInWater == 0) {
        vec4 sc2 = gbufferProjection * vec4(sunPosition, 1.0);
        if (sc2.w > 0.0) {
            vec2 sp2 = sc2.xy / sc2.w * 0.5 + 0.5;
            vec2 o = vec2(0.012 * viewHeight / viewWidth, 0.012);
            float vis = (skyMask(clamp(sp2, 0.0, 1.0)) + skyMask(clamp(sp2 + o, 0.0, 1.0)) + skyMask(clamp(sp2 - o, 0.0, 1.0))
                       + skyMask(clamp(sp2 + vec2(o.x, -o.y), 0.0, 1.0)) + skyMask(clamp(sp2 - vec2(o.x, -o.y), 0.0, 1.0))) * 0.2;
            vis *= 1.0 - smoothstep(0.0, 0.25, max(max(-sp2.x, sp2.x - 1.0), max(-sp2.y, sp2.y - 1.0)));
            vec2 gd = (texcoord - sp2) * vec2(viewWidth / viewHeight, 1.0);
            float r2 = dot(gd, gd);
            float glare = exp(-r2 * 5.0) * 0.35 + exp(-r2 * 40.0) * 0.5;
            float eyeSkyG = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);
            col += directLightColor() * glare * vis * dayG * eyeSkyG * 0.12 * SUN_GLARE_STRENGTH;
        }
    }
#endif

    float exposure = EXPOSURE;
#ifdef AUTO_EXPOSURE
    exposure *= mix(2.0, 1.0, clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0));
#endif
    col = tonemapLottes(safeColor(col) * clamp(exposure, 0.05, 20.0));
    col = mix(vec3(luma(col)), col, SATURATION);
    // colour grade: cool shadows, warm highlights, vibrance on dull colours
    float gl = luma(col);
    vec3 grade = mix(vec3(0.93, 0.98, 1.07), vec3(1.06, 1.0, 0.90), smoothstep(0.08, 0.75, gl));
    col *= mix(vec3(1.0), grade, COLOR_GRADE);
    col = clamp(col, 0.0, 1.0);

#ifdef VIGNETTE
    vec2 vc = texcoord - 0.5;
    col *= 1.0 - VIGNETTE_STRENGTH * pow(dot(vc, vc) * 2.0, 1.25);
#endif

    col = sqrt(clamp(safeColor(col), 0.0, 1.0));
    col += (noise - 0.5) / 255.0;
#ifdef SHOW_FPS
    float t = fpsText(gl_FragCoord.xy);
    if (t > 0.75) col = vec3(1.0);
    else if (t > 0.25) col *= 0.15;
#endif
    gl_FragData[0] = vec4(col, 1.0);
}
