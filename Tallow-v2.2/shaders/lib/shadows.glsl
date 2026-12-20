// Shadow map helpers. Distortion packs more resolution near the player,
// which is what lets a 1024px map look sharp on a GT 1030.

#define SHADOW_DISTORT 0.85

uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

vec3 distortShadow(vec3 p) {
    float f = length(p.xy) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT);
    return vec3(p.xy / f, p.z * 0.25);
}

// World-space offset along the normal, sized to the local shadow texel
float shadowNormalOffset(float dist) {
    float texel = 2.0 * shadowDistance / float(shadowMapResolution);
    return 1.5 * texel * ((1.0 - SHADOW_DISTORT) + SHADOW_DISTORT * min(dist / shadowDistance, 1.0));
}

#ifdef SHADOW_SAMPLING
uniform sampler2DShadow shadowtex0;
#if SHADOW_FILTER == 3
uniform sampler2D shadowtex1;   // raw depth for finding what's casting the shadow
#endif

float sampleShadow(vec3 shadowClip) {
    vec3 p = distortShadow(shadowClip) * 0.5 + 0.5;
    if (p.x <= 0.0 || p.x >= 1.0 || p.y <= 0.0 || p.y >= 1.0 || p.z >= 1.0) return 1.0;
    p.z -= 0.0002;
  #if SHADOW_FILTER == 1
    // 4 hardware-filtered taps = 16 effective comparisons, very cheap soft edges
    float t = 0.75 / float(shadowMapResolution);
    float s = shadow2D(shadowtex0, p + vec3( t,  t, 0.0)).x
            + shadow2D(shadowtex0, p + vec3(-t,  t, 0.0)).x
            + shadow2D(shadowtex0, p + vec3( t, -t, 0.0)).x
            + shadow2D(shadowtex0, p + vec3(-t, -t, 0.0)).x;
    return s * 0.25;
  #elif SHADOW_FILTER == 2
    // 4x4 grid of hardware-filtered taps: very soft, smooth, no grain
    float t = 1.0 / float(shadowMapResolution);
    float s = 0.0;
    for (int y = 0; y < 4; y++) {
        for (int x = 0; x < 4; x++) {
            s += shadow2D(shadowtex0, p + vec3((vec2(float(x), float(y)) - 1.5) * t, 0.0)).x;
        }
    }
    return s * 0.0625;
  #elif SHADOW_FILTER == 3
    // PCSS: sharp where the caster touches the ground, softer the farther the shadow falls
    float res = float(shadowMapResolution);
    float t = 1.0 / res;
    float f = length(shadowClip.xy) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT);  // local map magnification
    float texelWorld = 2.0 * shadowDistance / res * f;
    // 1) blocker search
    float blockerSum = 0.0, blockers = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float bd = texture2D(shadowtex1, p.xy + vec2(float(x), float(y)) * 5.0 * t).r;
            if (bd < p.z) { blockerSum += bd; blockers += 1.0; }
        }
    }
    if (blockers < 0.5) return 1.0;
    float blockDist = (p.z - blockerSum / blockers) * 2048.0;            // depth difference in blocks
    float radius = clamp(blockDist * 0.035 * PCSS_SOFTNESS / texelWorld, 0.6, 14.0);  // penumbra in texels
    // 2) filter with that radius (16 hardware-filtered taps)
    float s = 0.0;
    for (int y = 0; y < 4; y++) {
        for (int x = 0; x < 4; x++) {
            s += shadow2D(shadowtex0, p + vec3((vec2(float(x), float(y)) - 1.5) * (radius / 1.5) * t, 0.0)).x;
        }
    }
    return s * 0.0625;
  #else
    return shadow2D(shadowtex0, p).x;
  #endif
}
#endif
