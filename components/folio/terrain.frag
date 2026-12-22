#version 440
#extension GL_GOOGLE_include_directive : require
// Hills of folded paper along the foot of the page, lit from a light that goes
// slowly round.
//   /usr/lib/qt6/bin/qsb --qt6 -o terrain.qsb terrain.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 origin;
    float cell;
    float ridge;    // where the hills begin, down the page, in pixels
    float light;    // in radians
    float depth;    // how strong the shading is
};
#include "mesh.glsl"
void main() {
    vec2 p = origin + qt_TexCoord0 * size;
    vec2 middle, id;
    facet(p, cell, middle, id);
    float hill = ridge + cell * (0.9 * sin(middle.x / cell * 0.7 + 1.0) + 0.6 * sin(middle.x / cell * 1.9));
    float into = (middle.y - hill) / cell;
    // Which way it faces.
    float a = noise(id + 2.0) * 6.2832, lean = 0.35 + 0.65 * noise(id + 6.0);
    float lit = cos(a - light) * lean;
    float shown = smoothstep(-0.4, 0.3, into) * depth;
    float dark = max(0.0, 0.10 + 0.05 * min(into, 4.0) - lit * 0.24) * shown;
    float bright = max(0.0, lit - 0.2) * 0.55 * shown;
    fragColor = vec4(vec3(bright), min(1.0, bright + dark)) * qt_Opacity;
}
