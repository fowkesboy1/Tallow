// ======================= Tallow settings =======================
// Every line below shows up in the in-game shader options menu.

// ---- Lighting ----
#define SUN_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define AMBIENT_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define HAND_LIGHT
#define TORCH_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define NIGHT_BRIGHTNESS 0.05 // [0.05 0.1 0.2 0.3 0.5 0.75 1.0]
#define MIN_LIGHT 0.03 // [0.0 0.01 0.02 0.03 0.05 0.08]
#define EMISSIVE_BOOST 2.0 // [0.0 1.0 1.5 2.0 3.0 4.0]
#define GROUND_SHEEN
#define GROUND_SHEEN_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define FOLIAGE_GLOW 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define WAVING_PLANTS
#define WAVING_LEAVES
#define WAVE_SPEED 1.0 // [0.5 0.75 1.0 1.5 2.0]

// ---- Shadows ----
#define SHADOWS
#define SHADOW_FILTER 0 // [0 1 2 3]
#define PCSS_SOFTNESS 1.0 // [0.5 0.75 1.0 1.5 2.0]
//#define SHADOW_PLANTS
const int shadowMapResolution = 1024; // [512 768 1024 1536 2048 3072 4096]
const float shadowDistance = 48.0; // [32.0 48.0 64.0 80.0 96.0 128.0 160.0 192.0]
const float shadowDistanceRenderMul = 1.0;
const float sunPathRotation = -25.0; // [-40.0 -30.0 -25.0 -15.0 0.0 15.0 25.0 30.0 40.0]
#if SHADOW_FILTER == 3
const bool shadowHardwareFiltering0 = true;   // PCSS also reads the raw depth (shadowtex1)
#else
const bool shadowHardwareFiltering = true;
#endif

// ---- Water ----
#define WATER_WAVES
#define WATER_DETAIL 0 // [0 1]
//#define WATER_SSR
#define SSR_STEPS 24 // [16 24 32 48]
#define WATER_REFLECTIONS
#define WATER_ALPHA 0.85 // [0.5 0.6 0.7 0.8 0.85 0.9 0.95]
#define WATER_CLARITY 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define WATER_WAVE_HEIGHT 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define WATER_FOAM

// ---- Atmosphere ----
#define FOG_DENSITY 1.0 // [0.0 0.5 1.0 1.5 2.0 3.0]
#define STARS
#define SKY_CLOUDS
//#define CIRRUS_CLOUDS
#define SUN_SIZE 1.4 // [0.8 1.0 1.4 2.0 2.5 3.0]
#define MOON_SIZE 1.6 // [1.0 1.3 1.6 2.0 2.5 3.0]
#define MOON_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.5 2.0]
#define CLOUD_LIGHTING 1 // [0 1]
#define CLOUD_RELIEF 40.0 // [0.0 15.0 25.0 40.0 60.0 80.0]
#define CLOUD_AMOUNT 0.65 // [0.2 0.35 0.5 0.65 0.8 0.95]

// ---- Distance / LOD ----
#define DISTANT_LOD
#define DISTANT_LOD_STRENGTH 2.0 // [1.0 2.0 3.0 4.0]
#define DH_CLIP 0.6 // [0.4 0.5 0.6 0.7 0.8 0.9]
#define DH_FAKE_TEXTURE

// ---- Post processing ----
//#define SHOW_FPS
//#define TAA
#define TAA_BLEND 0.9 // [0.8 0.85 0.9 0.93 0.95]
#define TAA_SHARPEN 0.5 // [0.0 0.25 0.5 0.75 1.0]
#define SUN_GLARE
#define SUN_GLARE_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define COLOR_GRADE 0.35 // [0.0 0.35 0.5 1.0 1.5]
#define BLOOM
#define BLOOM_QUALITY 0 // [0 1]
#define BLOOM_STRENGTH 0.5 // [0.1 0.2 0.35 0.5 0.75 1.0]
//#define GODRAYS
#define GODRAY_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define GODRAY_SAMPLES 8 // [6 8 12 16 24 32]
#define AUTO_EXPOSURE
#define EXPOSURE 0.65 // [0.5 0.55 0.6 0.65 0.7 0.75 0.85 1.0 1.2 1.4]
#define SATURATION 1.0 // [0.8 0.85 0.9 1.0 1.12 1.25 1.4]
#define VIGNETTE
#define VIGNETTE_STRENGTH 0.35 // [0.15 0.25 0.35 0.5 0.7]

// Iris/OptiFine only recognise an on/off option if it appears in a plain #ifdef somewhere.
// These lines register options that are otherwise only used in combined conditions.
#ifdef HAND_LIGHT
#endif
#ifdef WAVING_PLANTS
#endif
#ifdef WAVING_LEAVES
#endif
#ifdef SHADOWS
#endif
#ifdef SHADOW_PLANTS
#endif
#ifdef WATER_WAVES
#endif
#ifdef WATER_SSR
#endif
#ifdef WATER_REFLECTIONS
#endif
#ifdef WATER_FOAM
#endif
#ifdef STARS
#endif
#ifdef SKY_CLOUDS
#endif
#ifdef CIRRUS_CLOUDS
#endif
#ifdef DISTANT_LOD
#endif
#ifdef DH_FAKE_TEXTURE
#endif
#ifdef SHOW_FPS
#endif
#ifdef SUN_GLARE
#endif
#ifdef BLOOM
#endif
#ifdef GODRAYS
#endif
#ifdef AUTO_EXPOSURE
#endif
#ifdef VIGNETTE
#endif
#ifdef GROUND_SHEEN
#endif
