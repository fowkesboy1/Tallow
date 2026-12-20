#include "/lib/settings.glsl"
#include "/lib/common.glsl"

varying vec4 glcolor;
varying vec3 viewPos;

/* DRAWBUFFERS:0 */
void main() {
    vec3 color = applyFog(toLinear(glcolor.rgb), viewPos, 1.0);
    gl_FragData[0] = vec4(safeColor(color), glcolor.a);
}
