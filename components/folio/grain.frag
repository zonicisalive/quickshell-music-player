#version 440
// The tooth of printed paper: fine specks and a faint unevenness, lighter and
// darker than what is under them. Built with:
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

float hash(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1030));
    p += dot(p, p.yx + 33.33);
    return fract((p.x + p.y) * p.x);
}
float soft(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void main() {
    vec2 px = qt_TexCoord0 * size / speck;
    float specks = hash(floor(px) + seed * 17.0) - 0.5;
    // The tooth stays where it is; only the specks flicker.
    float tooth = soft(px * 0.52) * 0.6 + soft(px * 0.21 + 40.0) * 0.4 - 0.5;
    float n = specks * 0.8 + tooth * 0.55;
    float alpha = abs(n) * strength * qt_Opacity;
    fragColor = vec4(n > 0.0 ? vec3(alpha) : vec3(0.0), alpha);
}
