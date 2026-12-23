#version 440
// The tooth of printed paper, worked out once on a tile that fits onto itself:
// fine specks in red, a faint unevenness in green. grain.frag lays it out.
//   /usr/lib/qt6/bin/qsb --qt6 -o tooth.qsb tooth.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};
const float SIDE = 512.0;

float hash(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1030));
    p += dot(p, p.yx + 33.33);
    return fract((p.x + p.y) * p.x);
}
// Begins again after `cells`.
float soft(vec2 p, float cells) {
    vec2 i = floor(p), f = fract(p), j = mod(i + 1.0, cells);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(vec2(j.x, i.y)), f.x), mix(hash(vec2(i.x, j.y)), hash(j), f.x), f.y);
}

void main() {
    vec2 px = floor(qt_TexCoord0 * SIDE);
    float tooth = soft((px + 0.5) * 266.0 / SIDE, 266.0) * 0.6 + soft((px + 0.5) * 108.0 / SIDE, 108.0) * 0.4;
    fragColor = vec4(hash(px), tooth, 0.0, 1.0);
}
