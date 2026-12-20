// Screen-space reflections on water (MAX preset). Only water pixels do any work.
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

/*
const int colortex2Format = RGBA16F;
*/

uniform sampler2D colortex0;
uniform sampler2D colortex2;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;

varying vec2 texcoord;

vec3 toView(vec2 uv, float d) {
    vec4 v = gbufferProjectionInverse * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
    return v.xyz / v.w;
}
vec2 toScreen(vec3 v) {
    vec4 c = gbufferProjection * vec4(v, 1.0);
    return c.xy / c.w * 0.5 + 0.5;
}

/* DRAWBUFFERS:0 */
void main() {
    vec3 col = texture2D(colortex0, texcoord).rgb;
    vec4 info = texture2D(colortex2, texcoord);

    if (info.a > 0.002 && isEyeInWater == 0) {
        vec3 n = vec3(info.xy, sqrt(max(1.0 - dot(info.xy, info.xy), 0.0)));
        float skyVis = info.z;
        vec3 vp = toView(texcoord, texture2D(depthtex0, texcoord).r);
        vec3 V = normalize(vp);
        vec3 R = reflect(V, n);
        float rUp = dot(R, upDir());

        // march along the reflected ray, step grows with distance
        vec3 pos = vp;
        vec3 stepV = R * (0.25 + 0.02 * length(vp));
        float noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
        pos += stepV * noise;
        vec2 hitUV = vec2(-1.0);
        // rays bent downward by waves would hit the seabed under the water: skip them
        int steps = rUp > 0.0 ? SSR_STEPS : 0;
        for (int i = 0; i < SSR_STEPS; i++) {
            if (i >= steps) break;
            pos += stepV;
            vec2 uv = toScreen(pos);
            if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 || pos.z > -0.05) break;
            float sd = texture2D(depthtex1, uv).r;
            if (sd < 1.0) {
                float sceneZ = toView(uv, sd).z;
                float diff = sceneZ - pos.z;               // > 0: ray went behind the surface
                if (diff > 0.0 && diff < length(stepV) * 2.5 + 0.5) {
                    // refine the hit with a few halving steps
                    vec3 a = pos - stepV, b = pos;
                    for (int j = 0; j < 4; j++) {
                        vec3 m = (a + b) * 0.5;
                        vec2 muv = toScreen(m);
                        if (toView(muv, texture2D(depthtex1, muv).r).z > m.z) b = m; else a = m;
                    }
                    hitUV = toScreen(b);
                    break;
                }
            }
            stepV *= 1.12;
        }

        if (hitUV.x >= 0.0) {
            // fade near screen edges where the reflection would pop
            vec2 e = min(hitUV, 1.0 - hitUV);
            float fade = smoothstep(0.0, 0.08, min(e.x, e.y));
            vec3 skyRefl = mix(ambientColor() * vec3(0.35, 0.42, 0.32), getSky(R), smoothstep(-0.02, 0.18, rUp)) * skyVis;
            vec3 hitCol = texture2D(colortex0, hitUV).rgb;
            col += (hitCol - skyRefl) * info.a * fade;
            col = max(col, 0.0);
        }
    }
    gl_FragData[0] = vec4(safeColor(col), 1.0);
}
