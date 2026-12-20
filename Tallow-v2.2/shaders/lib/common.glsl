#define COMMON_GLSL 1
// Shared uniforms + sky / lighting / fog. All lighting is done in linear space
// (gamma 2.0 approximation: x*x in, sqrt out) which is much cheaper than pow().

uniform float frameTimeCounter;
uniform float rainStrength;
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform vec3 cameraPosition;
uniform vec3 fogColor;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;

#ifdef DISTANT_HORIZONS
uniform float dhFarPlane;
#endif

const vec3 TORCH_COLOR = vec3(1.0, 0.56, 0.24);

#ifdef HAND_LIGHT
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
#endif

// Directions from Iris, made safe: if a uniform is ever empty for a frame, fall back instead of
// producing NaN (which would black out every pixel that frame).
// Same cost as a plain normalize(): the fallback only runs in the (whole-screen, same-for-every-
// pixel) case where Iris hands over an empty direction, so the branch is free.
vec3 upDir() {
    float l = dot(upPosition, upPosition);
    if (l > 1e-10) return upPosition * inversesqrt(l);
    vec3 g = gbufferModelView[1].xyz;
    float m = dot(g, g);
    return m > 1e-10 ? g * inversesqrt(m) : vec3(0.0, 1.0, 0.0);
}
vec3 sunDir() {
    float l = dot(sunPosition, sunPosition);
    if (l > 1e-10) return sunPosition * inversesqrt(l);
    return upDir();
}
vec3 lightDir() {
    float l = dot(shadowLightPosition, shadowLightPosition);
    if (l > 1e-10) return shadowLightPosition * inversesqrt(l);
    return sunDir();
}

// Never let an invalid number (NaN/inf) out of a shader: bloom would smear it over the whole
// screen and the frame would flash black.
vec3 safeColor(vec3 c) {
    if (c.r != c.r || c.g != c.g || c.b != c.b) return vec3(0.0);
    return clamp(c, vec3(0.0), vec3(30000.0));
}

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 toLinear(vec3 c) { return c * c; }

float sunElevation() { return dot(sunDir(), upDir()); }
float dayAmount(float e) { return smoothstep(-0.12, 0.12, e); }
float twilightAmount(float e) { return clamp(1.0 - abs(e) * 3.5, 0.0, 1.0); }

// ================= Atmosphere =================
// Analytic single scattering: air molecules (Rayleigh) scatter blue light, haze (Mie) scatters
// forward around the sun. Light reaching the air is dimmed by how much atmosphere it crossed,
// which is what turns sunsets orange. No lookup tables, no ray marching: a few exp() per call.

const vec3  ATM_TAU_R = vec3(5.8e-6, 13.5e-6, 33.1e-6) * 8000.0;  // vertical Rayleigh optical depth
const float ATM_TAU_M = 2.0e-6 * 1.11 * 1200.0;                  // vertical Mie optical depth
const vec3  ATM_TAU_O = vec3(0.65e-6, 1.881e-6, 0.085e-6) * 25000.0;  // ozone absorption: keeps twilight skies blue, not green
const float ATM_SUN   = 25.0;                                     // sky brightness scale (sun)
const float ATM_MOON  = 0.35;                                     // sky brightness scale (moon)

// Relative air mass for a direction whose cosine to straight up is mu (Kasten & Young 1989)
float airMass(float mu) {
    // clamp to [0, 1]: rounding can make a unit dot product 1.0000001, and acos() of that is NaN,
    // which turned the ambient light (and so every pixel) invalid for that frame = black flicker
    float m = clamp(mu, 0.0, 1.0);
    float z = 57.29578 * acos(m);
    return 1.0 / (m + 0.50572 * pow(96.07995 - z, -1.6364));
}

vec3 atmTransmittance(float mu) {
    return exp(-(ATM_TAU_R + ATM_TAU_M + ATM_TAU_O) * airMass(mu));
}

// Light scattered toward the viewer along dir, from a light source in direction L
vec3 atmScatter(vec3 dir, vec3 L, vec3 upN) {
    float mu  = dot(dir, upN);
    float muL = dot(L, upN);
    float nu  = dot(dir, L);
    float m = airMass(mu);
    vec3 tauR = ATM_TAU_R * m;
    float tauM = ATM_TAU_M * m;
    vec3 tau = tauR + tauM;
    float phaseR = 0.0597 * (1.0 + nu * nu);
    const float g = 0.76;
    float phaseM = 0.0796 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * nu, 1.5);
    // air high above sees a shorter path to the light than air at the horizon
    vec3 lightT = pow(atmTransmittance(muL), vec3(0.35 + 0.65 * (1.0 - max(mu, 0.0))));
    return (tauR * phaseR + tauM * (phaseM / 1.11)) / max(tau, vec3(1e-6)) * (1.0 - exp(-tau)) * lightT;
}

// Colour of the sun (day) or moon (night) light reaching the ground
vec3 directLightColor() {
    float e = sunElevation();
    vec3 sun = atmTransmittance(e) * vec3(1.24, 1.0, 0.84) * 2.3 * SUN_BRIGHTNESS * smoothstep(-0.02, 0.06, e);
    vec3 moon = vec3(0.30, 0.40, 0.70) * 0.22 * NIGHT_BRIGHTNESS * smoothstep(-0.02, 0.06, -e);
    vec3 c = sun + moon;
    return c * (1.0 - rainStrength * 0.85);
}

// Sky-light ambient colour: the sky above plus the sky toward the horizon
vec3 ambientColor() {
    vec3 upN = upDir();
    vec3 L = sunDir();
    float e = dot(L, upN);
    vec3 side = normalize(L - upN * e + upN * 0.0001);
    float sunVis = smoothstep(-0.12, 0.04, e);
    vec3 day = (atmScatter(upN, L, upN) + 0.5 * atmScatter(side, L, upN)) * ATM_SUN * sunVis * 0.38;
    vec3 night = vec3(0.06, 0.08, 0.16) * NIGHT_BRIGHTNESS * (1.0 - sunVis);
    vec3 c = day + night;
    c = mix(c, vec3(luma(c)) * 0.8, rainStrength * 0.7);
    return c * AMBIENT_BRIGHTNESS;
}

// Sky colour in view-space direction dir
vec3 getSky(vec3 dir) {
    vec3 upN = upDir();
    vec3 L = sunDir();
    float e = dot(L, upN);
    float up = dot(dir, upN);
    vec3 d = normalize(dir + upN * max(0.0, 0.002 - up));   // below the horizon: use horizon colour

    float sunVis = smoothstep(-0.12, 0.04, e);
    vec3 sky = atmScatter(d, L, upN) * ATM_SUN * sunVis;
    sky += atmScatter(d, -L, upN) * ATM_MOON * NIGHT_BRIGHTNESS * (1.0 - sunVis);    // moonlit sky
    float h = pow(1.0 - clamp(up, 0.0, 1.0), 3.0);
    sky += mix(vec3(0.004, 0.006, 0.016), vec3(0.012, 0.018, 0.035), h) * (0.3 + 0.7 * NIGHT_BRIGHTNESS) * (1.0 - sunVis);

    sky = mix(sky, vec3(luma(sky)), 0.3);                      // a touch paler, like a real hazy sky
    sky = mix(sky, vec3(luma(sky)) * 0.65, rainStrength * 0.8);
    sky *= mix(1.0, 0.18, smoothstep(0.0, 0.25, -up));   // darker below the horizon
    return sky;
}

// The sun itself: a bright disc with limb darkening (edges dimmer and redder than the centre)
vec3 sunDisc(vec3 dir) {
    vec3 L = sunDir();
    float cosA = dot(dir, L);
    float r = SUN_SIZE * 0.01745;                  // angular radius in radians
    float a = acos(clamp(cosA, -1.0, 1.0));
    if (a > r * 1.15) return vec3(0.0);
    float x = clamp(1.0 - a / r, 0.0, 1.0);       // 0 at the edge, 1 in the middle
    vec3 limb = pow(vec3(1.0 - (1.0 - x) * (1.0 - x)), vec3(0.22, 0.27, 0.32));
    float edge = smoothstep(r * 1.15, r * 0.95, a);  // soft anti-aliased rim
    return directLightColor() * limb * edge * 40.0;
}

// Lit geometry computes these once per vertex instead of once per pixel.
#ifndef DAY_F
  #define DAY_F dayAmount(sunElevation())
#endif
#ifndef AMB_C
  #define AMB_C ambientColor()
#endif
#ifndef SUN_C
  #define SUN_C directLightColor()
#endif
#ifndef FOG_SKY
  #define FOG_SKY(d) getSky(d)
#endif

// Light from a torch/lantern/etc held in either hand. Falls off like a placed torch.
vec3 handLight(vec3 viewPos, vec3 n) {
#ifdef HAND_LIGHT
    float lv = float(max(heldBlockLightValue, heldBlockLightValue2));
    if (lv < 0.5) return vec3(0.0);
    float d = length(viewPos);
    float f = clamp((lv - d) / 15.0, 0.0, 1.0);
    float facing = 0.4 + 0.6 * max(dot(n, -viewPos / max(d, 0.001)), 0.0);
    return TORCH_COLOR * (f * f * f * 1.8 + f * 0.12) * facing * TORCH_BRIGHTNESS;
#else
    return vec3(0.0);
#endif
}

// Main lighting model. lm = (blocklight, skylight) in 0..1
vec3 sceneLight(vec3 n, vec2 lm, float NdotL, float shadow) {
    float block = lm.x;
    float sky = lm.y;
    vec3 torch = TORCH_COLOR * (block * block * block * 1.8 + block * 0.12) * TORCH_BRIGHTNESS;
    vec3 minL = vec3(MIN_LIGHT);
#if defined NETHER
    vec3 amb = toLinear(fogColor) * 0.6 + vec3(0.16, 0.10, 0.08);
    return amb + torch + minL;
#elif defined END
    vec3 amb = vec3(0.20, 0.16, 0.28) * (0.85 + 0.15 * NdotL);
    return amb + torch + minL;
#else
    minL *= mix(1.0, NIGHT_BRIGHTNESS, (1.0 - DAY_F) * sky);
    vec3 upN = upDir();
    float nUp = dot(n, upN);
    vec3 skyLight = AMB_C * (0.55 + 0.45 * nUp);                              // skylight comes from above
    vec3 bounce = SUN_C * vec3(0.30, 0.33, 0.20) * 0.18 * (0.5 - 0.5 * nUp);  // warm light off the sunlit ground
    vec3 amb = (skyLight + bounce) * sky * sky;
  #ifdef SHADOWS
    float skyFade = smoothstep(0.1, 0.5, sky);
  #else
    float skyFade = smoothstep(0.55, 0.95, sky);
  #endif
    vec3 direct = SUN_C * NdotL * shadow * skyFade;
    return amb + direct + torch + minL;
#endif
}

// Distance fog + underwater / lava fog. borderAmt = how much to hide chunk edges.
vec3 applyFog(vec3 color, vec3 viewPos, float borderAmt) {
    float dist = length(viewPos);
    vec3 dir = viewPos / max(dist, 0.0001);
    float eyeSky = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);

    if (isEyeInWater == 1) {
        vec3 wc = vec3(0.02, 0.11, 0.16) * (0.15 + 0.85 * eyeSky);
        return mix(color, wc, 1.0 - exp(-dist * 0.07));
    } else if (isEyeInWater == 2) {
        return mix(color, vec3(1.0, 0.3, 0.05), 1.0 - exp(-dist * 1.2));
    } else if (isEyeInWater == 3) {
        return mix(color, vec3(0.7, 0.8, 0.9), 1.0 - exp(-dist * 1.0));
    }

#ifdef DISTANT_HORIZONS
    // with DH the world continues past the vanilla chunks, so fog at the LOD edge instead
    float border = smoothstep(dhFarPlane * 0.35, dhFarPlane * 0.5, dist) * borderAmt;
    float hazeRate = 0.0004;
#else
    float border = smoothstep(far * 0.65, far, dist) * borderAmt;
    float hazeRate = 0.0012;
#endif
#if defined NETHER
    vec3 fc = toLinear(fogColor);
    float f = max(border, (1.0 - exp(-dist * hazeRate * 3.4 * FOG_DENSITY)) * 0.85);
#elif defined END
    vec3 fc = toLinear(fogColor) * 0.6;
    float f = border;
#else
    vec3 fc = FOG_SKY(dir) * (0.12 + 0.88 * eyeSky);
    float haze = 1.0 - exp(-dist * hazeRate * FOG_DENSITY * (1.0 + rainStrength * 4.0));
    float f = max(border, haze);
#endif
    return mix(color, fc, f);
}
