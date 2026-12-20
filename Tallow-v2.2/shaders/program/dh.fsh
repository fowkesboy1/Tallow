#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#ifdef WATER
uniform sampler2D depthtex0;
#endif

in vec4 glcolor;
in vec2 lmcoord;
in vec3 viewPos;
in vec3 localPos;
in vec3 vNormal;
flat in int matId;

float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

/* DRAWBUFFERS:0 */
void main() {
    float dist = length(localPos);
    // the real chunks cover this range; LODs only fill in beyond them
    if (dist < far * DH_CLIP) discard;

    vec3 n = normalize(vNormal);
    if (!gl_FrontFacing) n = -n;

#ifdef WATER
    // don't draw LOD water on top of nearer real terrain
    vec2 suv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float d = texture2D(depthtex0, suv).r;
    if (d < 1.0) {
        vec4 vv = gbufferProjectionInverse * vec4(vec3(suv, d) * 2.0 - 1.0, 1.0);
        if (-vv.z / vv.w < -viewPos.z) discard;
    }
#endif

    vec3 albedo = glcolor.rgb;
#ifdef DH_FAKE_TEXTURE
    // per-block brightness speckle so flat LOD faces still read as blocks
    vec3 bp = floor(localPos + cameraPosition - n * 0.01);
    albedo *= 0.93 + 0.14 * hash13(bp);
#endif
    vec3 base = toLinear(albedo);

#if defined OVERWORLD
    float NdotL = matId == DH_BLOCK_LEAVES ? 0.65 : max(dot(n, lightDir()), 0.0);
#elif defined END
    float NdotL = max(dot(n, upDir()), 0.0);
#else
    float NdotL = 0.0;
#endif

    vec3 light = sceneLight(n, lmcoord, NdotL, 1.0);
    vec3 color = base * light;
    float alpha = glcolor.a;

    if (matId == DH_BLOCK_ILLUMINATED || matId == DH_BLOCK_LAVA) {
        color += base * EMISSIVE_BOOST * 0.6;
    }

#ifdef WATER
    if (matId == DH_BLOCK_WATER) {
        vec3 V = normalize(viewPos);
        float fres = 0.02 + 0.98 * pow(clamp(1.0 - dot(-V, n), 0.0, 1.0), 5.0);
        vec3 waterBase = base * vec3(0.55, 0.8, 0.95) * light;
      #if defined OVERWORLD && defined WATER_REFLECTIONS
        vec3 refl = getSky(reflect(V, n)) * smoothstep(0.5, 0.95, lmcoord.y) + waterBase * 0.3;
      #else
        vec3 refl = waterBase;
      #endif
        color = mix(waterBase, refl, fres);
        alpha = mix(WATER_ALPHA, 1.0, fres);
    }
#endif

    color = applyFog(color, viewPos, 1.0);
    gl_FragData[0] = vec4(safeColor(color), alpha);
}
