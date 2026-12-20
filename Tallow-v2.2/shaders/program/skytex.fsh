uniform sampler2D texture;

varying vec2 texcoord;
varying vec4 glcolor;

/* DRAWBUFFERS:0 */
void main() {
    vec4 c = texture2D(texture, texcoord) * glcolor;
#ifdef END
    gl_FragData[0] = vec4(c.rgb * c.rgb * 0.6, c.a);
#else
    // pushed into HDR so the sun and moon feed the bloom
    gl_FragData[0] = vec4(c.rgb * c.rgb * 3.0, c.a);
#endif
}
