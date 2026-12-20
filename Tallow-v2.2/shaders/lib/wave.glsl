// Waving plants / leaves. Must be identical in the shadow pass and gbuffers.
// IDs come from block.properties: 10001 = ground plants, 10002 = leaves & vines.

vec3 waveOffset(float id, vec3 wp, bool top) {
    vec3 o = vec3(0.0);
    float t = frameTimeCounter * WAVE_SPEED;
#ifdef WAVING_PLANTS
    if (id > 10000.5 && id < 10001.5 && top) {
        o.x = sin(t * 1.6 + wp.x * 0.7 + wp.z * 0.35) * 0.08 + sin(t * 3.1 + wp.z * 1.3) * 0.03;
        o.z = cos(t * 1.3 + wp.z * 0.6 + wp.x * 0.4) * 0.06 + cos(t * 2.7 + wp.x * 1.1) * 0.025;
    }
#endif
#ifdef WAVING_LEAVES
    if (id > 10001.5 && id < 10002.5) {
        o.x = sin(t * 1.2 + wp.x * 0.5 + wp.y * 0.9) * 0.035;
        o.y = sin(t * 1.7 + wp.z * 0.8 + wp.x * 0.3) * 0.02;
        o.z = cos(t * 1.1 + wp.z * 0.5 + wp.y * 0.7) * 0.035;
    }
#endif
    return o * (1.0 + rainStrength * 1.5);
}
