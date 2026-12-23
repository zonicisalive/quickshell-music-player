#version 440
// The tooth of printed paper over everything: fine specks and a faint unevenness,
// lighter and darker than what is under them. Both are on a tile; see tooth.frag.
//   /usr/lib/qt6/bin/qsb --qt6 -o grain.qsb grain.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // of the item, in pixels
    float speck;    // size of a speck, in pixels
    float strength;
    float seed;     // moves the specks about
};
layout(binding = 1) uniform sampler2D tile;
const float SIDE = 512.0;

void main() {
    vec2 px = qt_TexCoord0 * size / speck;
    // The tooth stays where it is; only the specks flicker.
    float specks = texture(tile, (floor(px) + 0.5 + floor(vec2(fract(seed * 0.618034), fract(seed * 0.754878)) * SIDE)) / SIDE).r - 0.5;
    float tooth = texture(tile, px / SIDE).g - 0.5;
    float n = specks * 0.8 + tooth * 0.55;
    float alpha = abs(n) * strength * qt_Opacity;
    fragColor = vec4(n > 0.0 ? vec3(alpha) : vec3(0.0), alpha);
}
