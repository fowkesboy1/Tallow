// Sky: analytic atmosphere + sun disc + stars + "picture" clouds (cumulus + cirrus).
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#ifdef MC_RENDER_STAGE_STARS
uniform int renderStage;
#endif
#ifdef SKY_CLOUDS
uniform sampler2D noisetex;     // = image/tallow_clouds.png (R cloud, G softened cloud, B/A its slope)
uniform int worldDay;
#endif

varying vec4 glcolor;
varying vec3 vSun;
varying vec3 vAmb;
varying vec3 vViewPos;

#ifdef SKY_CLOUDS
float hgPhase(float c, float g) {
    float g2 = g * g;
    return 0.0796 * (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * c, 1.5);
}

vec3 drawClouds(vec3 col, vec3 dir) {
    vec3 upN = upDir();
    float upDot = dot(dir, upN);
    if (upDot < 0.0) return col;

    vec3 wdir = mat3(gbufferModelViewInverse) * dir;
    vec3 L = lightDir();
    vec3 wL = mat3(gbufferModelViewInverse) * L;
    float cosL = dot(dir, L);
    float t = frameTimeCounter;
    vec2 wind = vec2(t * 0.0009, t * 0.0003);
    vec2 cam = cameraPosition.xz * 0.00003;

    // coverage drifts from day to day, more clouds when it rains
    float dayVar = sin(float(worldDay) * 2.39) * 0.5 + sin(float(worldDay) * 0.71 + 1.3) * 0.5;
    float cover = clamp(CLOUD_AMOUNT + dayVar * 0.12 + rainStrength * 0.35, 0.0, 1.0);
    float horizonFade = smoothstep(0.0, 0.06, upDot);

    // ---- cirrus: faint, high, wispy (one read of the cloud picture, stretched into streaks) ----
#ifdef CIRRUS_CLOUDS
    vec2 cuv = wdir.xz / (wdir.y + 0.03) * 0.03 * vec2(0.35, 1.6) + wind * 0.5 + cam * 0.3;
    float ci = texture2D(noisetex, cuv).g;
    float cir = smoothstep(0.66 - cover * 0.1, 0.98, ci) * horizonFade * (1.0 - rainStrength);
    vec3 cirCol = vSun * (0.4 + 2.5 * hgPhase(cosL, 0.7)) * 0.5 + vAmb * 1.1;
    col = mix(col, cirCol, cir * 0.22);
#endif

    // ---- cumulus: one smooth layer, made 3D by the slope of the cloud picture ----
    // The picture stores R = cloud, G = softened cloud, B/A = its slope, all in ONE read,
    // so the puffy shading needs no extra texture reads.
    vec2 layer = wdir.xz / (wdir.y + 0.025);         // flat layer in perspective + earth curvature
    float far = length(layer);
    vec2 uv = layer * 0.075 + wind + cam;
    float blurFar = smoothstep(2.5, 8.0, far);       // far away: softened copy = no shimmer
    vec4 ct = texture2D(noisetex, uv);
    float raw = mix(ct.r, ct.g, blurFar);
    float lo = 0.80 - cover * 0.40;
    float d = smoothstep(lo, lo + 0.18, raw);
    if (d > 0.002) {
        vec2 slope = (ct.ba - 0.5) * 0.25;                    // = change of softened cloud over ~6 texels
        vec3 nW = normalize(vec3(-slope.x * CLOUD_RELIEF, 1.0, -slope.y * CLOUD_RELIEF));
        float thick = smoothstep(lo, 1.0, ct.g);              // how deep the cloud is here
        float wrap = clamp(dot(nW, wL) * 0.8 + 0.2, 0.0, 1.0);  // sides facing the sun are lit
#if CLOUD_LIGHTING == 1
        // one read toward the sun: is there more cloud between this point and the light?
        vec2 toL = wL.xz / max(wL.y + 0.2, 0.2) * 0.02;
        float s1 = smoothstep(lo, lo + 0.25, texture2D(noisetex, uv + toL).g);
        float shade = exp(-(s1 * 1.8 + thick * 1.6));
#else
        float shade = exp(-thick * 1.6);
#endif
        float phase = mix(hgPhase(cosL, 0.6), hgPhase(cosL, -0.25), 0.4) * 12.566;
        // looking up at a cloud you see its base: darker where the cloud is thick
        float base = smoothstep(0.2, 0.8, wdir.y) * thick;
        vec3 sunPart = vSun * wrap * shade * (0.8 + 1.4 * phase) * (1.0 - 0.55 * base);
        vec3 ambPart = vAmb * (0.6 + 0.6 * nW.y - 0.35 * base);
        vec3 cloud = (sunPart + ambPart + vSun * 0.05) * (1.0 - rainStrength * 0.5);
        cloud += vSun * (1.0 - d) * d * 4.0 * hgPhase(cosL, 0.85) * 12.566 * 0.15;   // silver lining
        cloud = mix(cloud, col, smoothstep(3.0, 11.0, far) * 0.7);                   // aerial perspective
        col = mix(col, cloud, d * horizonFade);
    }
    return col;
}
#endif


#if defined OVERWORLD
uniform int moonPhase;    // 0 = full moon ... 4 = new moon ... 7

// The moon: a lit sphere with real phases, darker "seas", a soft rim and a faint glow.
// Only the few pixels around it do any work (one dot product decides for everyone else).
vec3 moonDisc(vec3 dir, out float cover) {
    cover = 0.0;
    vec3 M = -sunDir();                                  // Minecraft's moon sits opposite the sun
    float r = MOON_SIZE * 0.01745;                       // angular radius (radians)
    float c = dot(dir, M);
    if (c < 1.0 - 18.0 * r * r) return vec3(0.0);        // outside the moon and its glow
    vec3 upN = upDir();                                  // world up, so the moon doesn't turn when you look up/down
    vec3 side = abs(dot(M, upN)) < 0.95 ? upN : normalize(cross(upN, vec3(1.0, 0.0, 0.0)) + vec3(0.0, 0.0, 1e-4));
    vec3 right = normalize(cross(M, side));
    vec3 up2 = cross(right, M);
    vec2 p = vec2(dot(dir, right), dot(dir, up2)) / r;   // 1.0 at the moon's edge
    float d2 = dot(p, p);
    float night = 1.0 - smoothstep(-0.10, 0.05, sunElevation());
    float fullness = 0.5 + 0.5 * cos(float(moonPhase) * 0.785398);
    vec3 glow = vec3(0.55, 0.62, 0.80) * exp(-d2 * 0.35) * 0.06 * (0.25 + 0.75 * fullness);
    vec3 col = vec3(0.0);
    if (d2 < 1.2) {
        vec3 n = vec3(p, sqrt(max(1.0 - d2, 0.0)));      // sphere surface facing us
        float ph = float(moonPhase) * 0.785398;
        vec3 Ls = vec3(-sin(ph), 0.0, cos(ph));          // where sunlight hits it from (waning = lit on the left)
        float lit = smoothstep(-0.04, 0.10, dot(n, Ls));
        // lunar seas: a few soft dark patches
        float sea = smoothstep(0.42, 0.0, length(p - vec2(-0.28, 0.22)))
                  + smoothstep(0.30, 0.0, length(p - vec2(0.18, 0.36))) * 0.8
                  + smoothstep(0.34, 0.0, length(p - vec2(0.26, -0.08))) * 0.9
                  + smoothstep(0.22, 0.0, length(p - vec2(-0.10, -0.38))) * 0.7
                  + smoothstep(0.16, 0.0, length(p - vec2(-0.45, -0.10))) * 0.6;
        float albedo = 0.82 - 0.40 * clamp(sea, 0.0, 1.0);
        float limb = 0.82 + 0.18 * n.z;
        col = vec3(0.93, 0.95, 1.0) * albedo * limb * (lit * 2.2 + 0.012) * MOON_BRIGHTNESS;
        cover = smoothstep(1.05, 0.95, sqrt(d2)) * night;
    }
    return mix(glow * MOON_BRIGHTNESS * night, col, cover);
}
#endif

/* DRAWBUFFERS:0 */
void main() {
#ifdef MC_RENDER_STAGE_STARS
    bool isStar = renderStage == MC_RENDER_STAGE_STARS;
#else
    bool isStar = glcolor.r == glcolor.g && glcolor.g == glcolor.b && glcolor.r > 0.0;
#endif

    vec3 dir = normalize(vViewPos);

    vec3 color = getSky(dir);
    if (isStar) {
#ifdef STARS
        float night = 1.0 - dayAmount(sunElevation());
        color += vec3(0.9, 0.95, 1.0) * glcolor.r * 2.0 * night * (1.0 - rainStrength);
#endif
    }
#if defined OVERWORLD
    color += sunDisc(dir) * (1.0 - rainStrength);
    float moonCover;
    vec3 moonCol = moonDisc(dir, moonCover) * (1.0 - rainStrength);
    moonCover *= 1.0 - rainStrength;
    color = mix(color + moonCol * (1.0 - moonCover), moonCol, moonCover);   // the disc hides stars behind it
  #ifdef SKY_CLOUDS
    color = drawClouds(color, dir);
  #endif
#endif
    gl_FragData[0] = vec4(safeColor(color), 1.0);
}
