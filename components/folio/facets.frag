#version 440
#extension GL_GOOGLE_include_directive : require
// A picture seen in folded paper: each facet shows a piece from somewhere else.
//   /usr/lib/qt6/bin/qsb --qt6 -o facets.qsb facets.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // of the item as shown, in pixels
    vec2 origin;    // where it is on the page; the folds stay with the page
    float cell;
    float broken;   // 0 whole .. 1 in pieces
    float ghost;    // how far copies of it trail below, in pixels
};
layout(binding = 1) uniform sampler2D source;
#include "mesh.glsl"

vec4 look(vec2 p) {
    vec2 uv = (p - origin) / size;
    return uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 ? vec4(0.0) : texture(source, uv);
}
void main() {
    vec2 p = origin + qt_TexCoord0 * size;
    vec2 middle, id;
    facet(p, cell, middle, id);
    float a = (noise(id + 11.0) - 0.5) * 1.5 * broken, c = cos(a), s = sin(a);
    vec2 q = p - middle;
    q = vec2(c * q.x - s * q.y, s * q.x + c * q.y) * (1.0 + (noise(id + 5.0) - 0.4) * 0.7 * broken);
    vec2 from = middle + q + (vec2(noise(id + 21.0), noise(id + 34.0)) - 0.5) * cell * 1.1 * broken;
    vec4 sum = look(from);
    if (ghost > 0.5) {
        for (int k = 1; k < 4; k++) {
            vec4 copy = look(from - vec2(0.0, ghost * float(k))) * (0.42 - 0.1 * float(k));
            sum += copy * (1.0 - sum.a);
        }
    }
    // Some facets are turned too far to show much.
    fragColor = sum * (1.0 - broken * 0.7 * noise(id + 8.0)) * qt_Opacity;
}
