#include "/lib/settings.glsl"
#include "/lib/taa_jitter.glsl"

// Sun, moon, End sky texture
varying vec2 texcoord;
varying vec4 glcolor;

#if !defined END
uniform vec3 sunPosition;
  #if defined MC_RENDER_STAGE_SUN || defined MC_RENDER_STAGE_MOON
uniform int renderStage;
  #endif
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    gl_Position = taaJitter(ftransform());
#if !defined END
    // The sky shader draws its own round sun and moon, so Minecraft's square ones are dropped here, in the
    // vertex shader: its 4 corners are moved off screen and not a single pixel of it gets shaded.
    bool isSun = false;
  #ifdef MC_RENDER_STAGE_SUN
    isSun = renderStage == MC_RENDER_STAGE_SUN;
  #endif
  #ifdef MC_RENDER_STAGE_MOON
    if (renderStage == MC_RENDER_STAGE_MOON) isSun = true;
  #endif
    vec3 vdir = (gl_ModelViewMatrix * gl_Vertex).xyz;
    float l = dot(vdir, vdir) * dot(sunPosition, sunPosition);
    if (l > 0.0 && abs(dot(vdir, sunPosition) * inversesqrt(l)) > 0.9) isSun = true;   // sun OR moon; works even without renderStage
    if (isSun) gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
#endif
}
