#include "/lib/settings.glsl"

#ifdef WATER
  #ifdef WATER_SSR
/* DRAWBUFFERS:02 */
  #else
/* DRAWBUFFERS:0 */
  #endif
#endif

varying vec3 vAmbient;
varying vec3 vDirect;
varying vec3 vFogSky;
varying float vDay;
#if defined OVERWORLD && defined GROUND_SHEEN && !defined HAND && !defined WATER
varying float vSheen;
#endif
#define DAY_F vDay
#define AMB_C vAmbient
#define SUN_C vDirect
#define FOG_SKY(d) vFogSky
#include "/lib/common.glsl"

#if defined SHADOWS && defined OVERWORLD && !defined HAND
  #define SHADOW_SAMPLING 1
#endif
#include "/lib/shadows.glsl"

uniform sampler2D texture;
#ifdef WATER
uniform sampler2D depthtex1;
#endif
#ifdef ENTITY
uniform vec4 entityColor;
#endif

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 viewPos;
varying vec3 vNormal;
varying vec3 worldPos;
varying float blockId;

#ifdef SHADOW_SAMPLING
varying vec3 shadowPos;
varying float shadowFade;
#endif

void main() {
    bool foliage = blockId > 10000.5 && blockId < 10002.5;
#if defined TERRAIN && defined DISTANT_LOD
    // far-away blocks read smaller mip levels: softer, flatter, less texture bandwidth
    float lodBias = foliage ? 0.0 : DISTANT_LOD_STRENGTH * smoothstep(far * 0.3, far, length(viewPos));
    vec4 albedo = texture2D(texture, texcoord, lodBias) * glcolor;
#elif defined WATER
    // water ignores Minecraft's water texture entirely (no streaks/pattern), only the biome tint;
    // stained glass, ice etc. still use their textures
    // water = tagged 10003, OR anything in this pass that isn't tagged as glass/ice/etc.
    // (so water still gets the shader look even if the block ID lookup fails)
    bool isWaterBlock = (blockId > 10002.5 && blockId < 10003.5) || blockId < 0.5;
    vec4 albedo = isWaterBlock ? glcolor : texture2D(texture, texcoord) * glcolor;
#else
    vec4 albedo = texture2D(texture, texcoord) * glcolor;
#endif
#if !defined WATER && !defined SOLID
    // only cutout geometry tests alpha; a discard in the solid pass would turn off
    // early depth rejection, so hidden pixels would get fully shaded for nothing
    if (albedo.a < 0.1) discard;
#endif
#ifdef ENTITY
    albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);
#endif

    vec3 base = toLinear(albedo.rgb);
    vec3 n = dot(vNormal, vNormal) > 1e-8 ? normalize(vNormal) : upDir();

#if defined OVERWORLD
    vec3 L = lightDir();
    float NdotL = foliage ? 0.4 + 0.25 * max(dot(n, L), 0.0) : max(dot(n, L), 0.0);
#elif defined END
    float NdotL = max(dot(n, upDir()), 0.0);
#else
    float NdotL = 0.0;
#endif

    float shadow = 1.0;
#ifdef SHADOW_SAMPLING
    if (NdotL > 0.0) shadow = mix(sampleShadow(shadowPos), 1.0, shadowFade);
#endif

    vec3 light = sceneLight(n, lmcoord, NdotL, shadow);
    light += handLight(viewPos, n);
    vec3 color = base * light;
#if defined OVERWORLD
    // light shining *through* grass and leaves when you look toward the sun
    if (foliage) {
        float through = pow(max(dot(normalize(viewPos), L), 0.0), 6.0);
        color += base * vDirect * through * shadow * smoothstep(0.5, 0.95, lmcoord.y) * 0.55 * FOLIAGE_GLOW;
    }
  #if defined GROUND_SHEEN && !defined HAND && !defined WATER
    color += vDirect * vSheen * shadow;   // one multiply-add per pixel
  #endif
#endif
    float alpha = albedo.a;
    vec4 ssrInfo = vec4(0.0);   // water normal + reflection weight for the reflection pass

#ifdef TERRAIN
    // glowing blocks: lava, glowstone, torches, lanterns...
    if (blockId > 10003.5 && blockId < 10004.5) {
        color += base * smoothstep(0.3, 0.85, luma(albedo.rgb)) * EMISSIVE_BOOST;
    }
#endif

#ifdef WATER
    if (isWaterBlock) {
        vec3 V = normalize(viewPos);
        float viewDist = length(viewPos);
        vec3 wn = mat3(gbufferModelViewInverse) * n;
        bool topFace = wn.y > 0.5;

        // ---- how much water is between the surface and the ground behind it ----
        // one read of the depth buffer as it was before water was drawn
        vec2 suv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
        float behind = texture2D(depthtex1, suv).r;
        float thickness = 8.0;
        if (behind > 0.0 && behind < 1.0) {
            vec4 bp = gbufferProjectionInverse * vec4(vec3(suv, behind) * 2.0 - 1.0, 1.0);
            thickness = max(length(bp.xyz / bp.w) - viewDist, 0.0);
        } else if (behind >= 1.0) {
            thickness = 64.0;
        }
        if (isEyeInWater == 1) thickness = 2.0;

        // ---- waves: 6 directional sines, detail fades with distance (no shimmer far away) ----
        vec3 nn = n;
        float waveH = 0.0;
      #ifdef WATER_WAVES
        if (topFace) {
            float t = frameTimeCounter * 0.9;
            vec2 p = worldPos.xz;
            // cheap domain warp breaks up the repeating grid look
            p += vec2(sin(p.y * 0.37 + t * 0.21), sin(p.x * 0.31 - t * 0.17)) * 0.9;
            float detail = 1.0 - smoothstep(16.0, 64.0, viewDist);
            vec2 d = vec2(0.0);
            vec2 k; float ph;
            k = vec2( 0.80,  0.60) * 0.9; ph = dot(p, k) + t * 1.3; d += k * cos(ph) * 0.070; waveH += sin(ph) * 0.070;
            k = vec2(-0.62,  0.78) * 1.53; ph = dot(p, k) + t * 1.8; d += k * cos(ph) * 0.040; waveH += sin(ph) * 0.040;
            k = vec2( 0.99, -0.12) * 2.91; ph = dot(p, k) + t * 2.5; d += k * cos(ph) * 0.022; waveH += sin(ph) * 0.022;
          #if WATER_DETAIL == 1
            k = vec2(-0.21, -0.98) * 4.37; ph = dot(p, k) + t * 3.4; d += k * cos(ph) * 0.012 * detail;
            k = vec2( 0.53, -0.85) * 7.43; ph = dot(p, k) + t * 4.6; d += k * cos(ph) * 0.007 * detail;
            k = vec2(-0.96,  0.27) * 11.9; ph = dot(p, k) + t * 6.1; d += k * cos(ph) * 0.004 * detail;
          #endif
            d *= WATER_WAVE_HEIGHT * (1.0 + rainStrength);
            nn = normalize(mat3(gbufferModelView) * normalize(vec3(-d.x, 1.0, -d.y)));
        }
      #endif

        // ---- Fresnel (Schlick, water F0 = 0.02) ----
        float cosT = max(dot(-V, nn), 0.0);
        float fres = 0.02 + 0.98 * pow(clamp(1.0 - cosT, 0.0, 1.0), 5.0);
        if (isEyeInWater == 1) fres = 0.02 + 0.98 * pow(clamp(1.0 - abs(dot(V, nn)), 0.0, 1.0), 5.0);

        // ---- body colour: light scattered inside the water, tinted by biome colour ----
        vec3 biome = toLinear(glcolor.rgb);
        vec3 scatter = mix(vec3(luma(biome)), biome, 0.6) * vec3(0.05, 0.19, 0.21) * light;
        float skyVis = smoothstep(0.5, 0.95, lmcoord.y);

        // ---- reflection: sky, with the horizon band darkened to fake distant shoreline ----
        vec3 R = reflect(V, nn);
        vec3 refl = scatter;
      #ifdef WATER_REFLECTIONS
        #if defined OVERWORLD
        float rUp = dot(R, upDir());
        vec3 shore = vAmbient * vec3(0.35, 0.42, 0.32);
        refl = mix(shore, getSky(R), smoothstep(-0.02, 0.18, rUp)) * skyVis + scatter * (1.0 - skyVis);
        #else
        refl = toLinear(fogColor) * 0.5;
        #endif
      #endif
        color = mix(scatter, refl, fres);

        // ---- sun glint: GGX highlight, sharper on calm water, sparkly on waves ----
      #if defined OVERWORLD
        vec3 L = lightDir();
        vec3 H = normalize(L - V);
        float NdotH = max(dot(nn, H), 0.0);
        float a2 = 0.0016 + rainStrength * 0.01;
        float dd = NdotH * NdotH * (a2 - 1.0) + 1.0;
        float ggx = a2 / (3.14159 * dd * dd);
        color += vDirect * min(ggx, 25.0) * fres * shadow * skyVis * 0.25;
      #endif

        // ---- opacity from depth: shallow water is clear, deep water is dark ----
        float absorb = 1.0 - exp(-thickness * 0.35 * WATER_CLARITY);
        alpha = mix(0.08, WATER_ALPHA, absorb);

        // ---- shoreline foam ----
      #ifdef WATER_FOAM
        if (topFace && isEyeInWater == 0) {
            // soft foam lines that roll in toward the shore; starts a little offshore
            // so block edges don't get a hard white outline
            float band = smoothstep(0.04, 0.18, thickness) * (1.0 - smoothstep(0.2, 0.7, thickness));
            float wobble = sin(worldPos.x * 1.3 + worldPos.z * 0.7) + sin(worldPos.z * 1.9 - frameTimeCounter * 0.4);
            float lines = smoothstep(0.55, 1.0, sin(thickness * 18.0 - frameTimeCounter * 2.2 + wobble * 1.5 + waveH * 8.0));
            float foam = band * lines * 0.45;
            color = mix(color, (vAmbient + vDirect * shadow * 0.6) * 0.8 * skyVis + light * 0.2, foam);
            alpha = max(alpha, foam);
        }
      #endif

        alpha = mix(alpha, 1.0, fres);
        ssrInfo = vec4(nn.xy, skyVis, fres * alpha);
    }
#endif

    color = applyFog(color, viewPos, 1.0);
    gl_FragData[0] = vec4(safeColor(color), alpha);
#ifdef WATER
#if defined WATER && defined WATER_SSR
    gl_FragData[1] = ssrInfo;   // extra buffer only exists when reflections are on
#endif
#endif
}
