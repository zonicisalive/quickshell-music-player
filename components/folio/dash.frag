#version 440
// A fine line of dashes, for FolioThread.
//   /usr/lib/qt6/bin/qsb --qt6 -o dash.qsb dash.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 ink;
    float whole;    // 1 for a line without gaps
};
void main() {
    vec2 p = qt_TexCoord0 * size;
    float across = clamp(1.0 - abs(p.y - size.y * 0.5), 0.0, 1.0);
    float at = mod(p.x + 0.5, 8.0);
    float along = max(whole, clamp(at + 0.5, 0.0, 1.0) * clamp(5.5 - at, 0.0, 1.0));
    fragColor = vec4(ink.rgb, 1.0) * ink.a * across * along * qt_Opacity;
}
