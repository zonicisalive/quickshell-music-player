#version 440
// The folds of FolioGround, painted once: red is how much darker the paper is there,
// green how much lighter. How strong that shows is up to the tone of the page.
// The paper itself is laid under them here, so nothing has to be blended.
//   /usr/lib/qt6/bin/qsb --qt6 -o folds.qsb folds.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float shade;
    float shine;
    float much;
    vec4 paper;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float dark = c.r * shade * much, bright = c.g * shine * much;
    fragColor = vec4(vec3(bright) + paper.rgb * (1.0 - dark - bright), 1.0);
}
