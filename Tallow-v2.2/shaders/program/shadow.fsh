uniform sampler2D texture;

varying vec2 texcoord;
varying vec4 glcolor;
varying float isWater;

// Only the shadow *depth* is used, so nothing is written to a colour buffer.
void main() {
#ifndef SOLID
    // cutout geometry (leaves, glass panes...) needs the alpha test; fully solid blocks skip the texture read
    if (texture2D(texture, texcoord).a < 0.1 || isWater > 0.5) discard;
#endif
}
