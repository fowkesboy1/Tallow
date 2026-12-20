#include "/lib/settings.glsl"
#include "/lib/common.glsl"

uniform sampler2D texture;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 viewPos;

/* DRAWBUFFERS:0 */
void main() {
    vec4 albedo = texture2D(texture, texcoord) * glcolor;
#ifdef UNLIT
    gl_FragData[0] = albedo;
#else
  #if defined CLOUDS || defined WEATHER
    if (albedo.a < 0.01) discard;
  #else
    if (albedo.a < 0.1) discard;
  #endif
    vec3 base = toLinear(albedo.rgb);
  #if defined CLOUDS && defined OVERWORLD
    vec3 color = base * (ambientColor() * 1.3 + directLightColor() * 0.45);
    color = applyFog(color, viewPos, 0.0);
  #else
    vec3 color = base * (sceneLight(upDir(), lmcoord, 0.5, 1.0) + handLight(viewPos, -normalize(viewPos)));
    color = applyFog(color, viewPos, 1.0);
  #endif
    gl_FragData[0] = vec4(safeColor(color), albedo.a);
#endif
}
