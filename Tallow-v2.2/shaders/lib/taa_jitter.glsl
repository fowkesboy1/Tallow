// Sub-pixel camera jitter for TAA (Halton 2,3 sequence, 8 positions).
#ifdef TAA
uniform int frameCounter;
#ifndef COMMON_GLSL
uniform float viewWidth;
uniform float viewHeight;
#endif

vec4 taaJitter(vec4 pos) {
    vec2 h[8];
    h[0] = vec2(0.500, 0.333); h[1] = vec2(0.250, 0.667); h[2] = vec2(0.750, 0.111); h[3] = vec2(0.125, 0.444);
    h[4] = vec2(0.625, 0.778); h[5] = vec2(0.375, 0.222); h[6] = vec2(0.875, 0.556); h[7] = vec2(0.063, 0.889);
    int i = frameCounter - (frameCounter / 8) * 8;
    pos.xy += (h[i] - 0.5) * 2.0 / vec2(viewWidth, viewHeight) * pos.w;
    return pos;
}
#else
vec4 taaJitter(vec4 pos) { return pos; }
#endif
