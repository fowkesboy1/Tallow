#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/taa_jitter.glsl"

varying vec4 glcolor;
varying vec3 vSun;
varying vec3 vAmb;
varying vec3 vViewPos;

void main() {
    glcolor = gl_Color;
    // light colours for the clouds, once per sky vertex instead of per pixel
    vSun = safeColor(directLightColor());
    vAmb = safeColor(ambientColor());

    vec4 v = gl_Vertex;
    // Minecraft's sky is a flat disc 16 blocks overhead that stops ~2 degrees above the horizon,
    // leaving a strip nothing draws into. Pulling the disc's outer edge down turns it into a
    // shallow cone that reaches below the horizon, so the sky shader covers that strip itself
    // (free: it's 8 vertices, instead of an extra full-screen check every frame).
    if (abs(v.y - 16.0) < 0.5 && dot(v.xz, v.xz) > 250000.0) v.y = -48.0;

    vec4 vp = gl_ModelViewMatrix * v;
    vViewPos = vp.xyz;                       // view direction straight from the geometry (cheap, RenderScale-proof)
    gl_Position = taaJitter(gl_ProjectionMatrix * vp);
}
