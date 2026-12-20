#include "/lib/settings.glsl"
#include "/lib/taa_jitter.glsl"

// Particles, clouds, rain/snow, block-breaking overlay
varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 viewPos;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lmcoord = clamp((lmcoord - 0.03125) * 1.06667, 0.0, 1.0);
    glcolor = gl_Color;
    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    viewPos = vp.xyz;
    gl_Position = taaJitter(gl_ProjectionMatrix * vp);
}
