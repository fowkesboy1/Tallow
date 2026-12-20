#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/shadows.glsl"
#include "/lib/wave.glsl"

uniform mat4 shadowModelViewInverse;

attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;

varying vec2 texcoord;
varying vec4 glcolor;
varying float isWater;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    isWater = float(mc_Entity.x > 10002.5 && mc_Entity.x < 10003.5);

    vec4 sv = gl_ModelViewMatrix * gl_Vertex;                       // Minecraft's own shadow-space position
    vec3 pp = (shadowModelViewInverse * sv).xyz;
    vec3 waveS = mat3(shadowModelView) * waveOffset(mc_Entity.x, pp + cameraPosition, gl_MultiTexCoord0.t < mc_midTexCoord.t);
    if (waveS == waveS && dot(waveS, waveS) < 1.0) sv.xyz += waveS;  // waving added as an offset only

    gl_Position = gl_ProjectionMatrix * sv;
    gl_Position.xyz = distortShadow(gl_Position.xyz);
#ifndef SHADOW_PLANTS
    // grass & flowers don't cast sun shadows: move them off the shadow map so they're culled before rasterizing
    if (mc_Entity.x > 10000.5 && mc_Entity.x < 10001.5) gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
#endif
}
