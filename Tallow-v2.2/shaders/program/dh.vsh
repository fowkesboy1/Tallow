// Distant Horizons LOD terrain / water (Iris only).
// DH hands us simplified, untextured geometry: one colour per block face.
// dhMaterialId and the DH_BLOCK_* constants are declared by Iris itself.

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/taa_jitter.glsl"

uniform mat4 dhProjection;

out vec4 glcolor;
out vec2 lmcoord;
out vec3 viewPos;
out vec3 localPos;
out vec3 vNormal;
flat out int matId;

void main() {
    glcolor = gl_Color;
    lmcoord = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667, 0.0, 1.0);
    vNormal = normalize(gl_NormalMatrix * gl_Normal);
    matId = dhMaterialId;

    vec3 vPos = gl_Vertex.xyz;
#ifndef WATER
    // snap to the block grid to stop far-away LODs from jittering
    vec3 cameraOffset = fract(cameraPosition);
    vPos = floor(vPos + cameraOffset + 0.5) - cameraOffset;
#endif
    vec4 vp = gl_ModelViewMatrix * vec4(vPos, 1.0);
    viewPos = vp.xyz;
    localPos = (gbufferModelViewInverse * vp).xyz;
    gl_Position = taaJitter(dhProjection * vp);
}
