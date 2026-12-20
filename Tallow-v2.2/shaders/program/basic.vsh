#include "/lib/settings.glsl"
#include "/lib/taa_jitter.glsl"

// Untextured lines (block outline, leash, debug)
varying vec4 glcolor;
varying vec3 viewPos;

void main() {
    glcolor = gl_Color;
    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    viewPos = vp.xyz;
    gl_Position = taaJitter(gl_ProjectionMatrix * vp);
}
