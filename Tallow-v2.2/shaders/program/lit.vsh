// Lit geometry: terrain, block entities, entities, hand, water.
// Wrapper files define one of TERRAIN / BLOCK / ENTITY / HAND / WATER
// and one of OVERWORLD / NETHER / END.

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/shadows.glsl"
#include "/lib/wave.glsl"
#include "/lib/taa_jitter.glsl"

attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 viewPos;
varying vec3 vNormal;
varying vec3 worldPos;
varying float blockId;
varying vec3 vAmbient;
varying vec3 vDirect;
varying vec3 vFogSky;
varying float vDay;
#if defined OVERWORLD && defined GROUND_SHEEN && !defined HAND && !defined WATER
varying float vSheen;   // sun sheen, worked out per corner instead of per pixel (costs ~nothing)
#endif

#if defined SHADOWS && defined OVERWORLD && !defined HAND
varying vec3 shadowPos;
varying float shadowFade;
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lmcoord = clamp((lmcoord - 0.03125) * 1.06667, 0.0, 1.0);
    glcolor = gl_Color;
    vec3 nn = gl_NormalMatrix * gl_Normal;
    vNormal = dot(nn, nn) > 1e-8 ? normalize(nn) : vec3(0.0, 1.0, 0.0);

    blockId = 0.0;
#if defined TERRAIN || defined WATER
    blockId = mc_Entity.x;
#endif

    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    vec3 pp = (gbufferModelViewInverse * vp).xyz;
    worldPos = pp + cameraPosition;

#ifdef TERRAIN
    // waving is a small offset on top of Minecraft's own position: a bad camera value for one
    // frame can only stop the waving, never move the terrain off screen
    vec3 waveW = waveOffset(blockId, worldPos, gl_MultiTexCoord0.t < mc_midTexCoord.t);
    vec3 waveV = mat3(gbufferModelView) * waveW;
    if (waveV == waveV && dot(waveV, waveV) < 1.0) { vp.xyz += waveV; pp += waveW; }
#endif

    viewPos = vp.xyz;
    vAmbient = safeColor(ambientColor());
    vDay = clamp(dayAmount(sunElevation()), 0.0, 1.0);
    vDirect = safeColor(directLightColor());
#if defined OVERWORLD
    vFogSky = safeColor(getSky(normalize(vp.xyz + vec3(0.0, 0.0, -1e-4))));
#else
    vFogSky = vec3(0.0);
#endif
    gl_Position = taaJitter(gl_ProjectionMatrix * vp);

#if defined OVERWORLD && defined GROUND_SHEEN && !defined HAND && !defined WATER
    // rough sun reflection (GGX, roughness 0.68, F0 4%): the bright sheen on grass toward a low sun.
    // Blocks are flat and the lobe is wide, so per-corner is indistinguishable from per-pixel.
    vSheen = 0.0;
    if (!(blockId > 10000.5 && blockId < 10002.5)) {
        vec3 L = lightDir();
        vec3 Vd = -normalize(vp.xyz + vec3(0.0, 0.0, -1e-4));
        vec3 Hh = normalize(L + Vd);
        float NdotL = max(dot(vNormal, L), 0.0);
        float NdotV = max(dot(vNormal, Vd), 0.001);
        float NdotH = max(dot(vNormal, Hh), 0.0);
        float VdotH = max(dot(Vd, Hh), 0.0);
        const float a = 0.68 * 0.68;
        float a2 = a * a;
        float dd = NdotH * NdotH * (a2 - 1.0) + 1.0;
        float D = a2 / (3.14159 * dd * dd);
        float F = 0.04 + 0.96 * pow(clamp(1.0 - VdotH, 0.0, 1.0), 5.0);
        float k = a * 0.5;
        float vis = 0.25 / ((NdotL * (1.0 - k) + k) * (NdotV * (1.0 - k) + k));
        vSheen = clamp(D * F * vis * NdotL, 0.0, 4.0) * smoothstep(0.5, 0.95, lmcoord.y) * GROUND_SHEEN_STRENGTH;
    }
#endif

#if defined SHADOWS && defined OVERWORLD && !defined HAND
    vec3 wn = mat3(gbufferModelViewInverse) * vNormal;
    float dist = length(pp);
    vec3 sp = pp + wn * shadowNormalOffset(dist);
    shadowPos = (shadowProjection * (shadowModelView * vec4(sp, 1.0))).xyz;
    shadowFade = clamp((length(pp.xz) - shadowDistance * 0.8) / (shadowDistance * 0.2), 0.0, 1.0);
#endif
}
