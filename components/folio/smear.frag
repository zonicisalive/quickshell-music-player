#version 440
// Motion blur: the picture averaged along the way it moved while the shutter
// was open: sideways, towards a point, and round it. Built with:
//   /usr/lib/qt6/bin/qsb --qt6 -o smear.qsb smear.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // of the item, in pixels
    vec2 middle;    // what it zooms and turns about, in pixels
    vec2 run;       // pixels moved
    float zoom;     // as a logarithm
    float spin;     // in radians
};
layout(binding = 1) uniform sampler2D source;

const int STEPS = 18;

void main() {
    vec2 at = qt_TexCoord0 * size - middle;
    // Each pixel starts a little differently, so no copies show.
    float jitter = fract(sin(dot(qt_TexCoord0 * size, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    vec4 sum = vec4(0.0);
    for (int i = 0; i < STEPS; i++) {
        float t = (float(i) + 0.5 + jitter) / float(STEPS) - 0.5;
        float a = spin * t, c = cos(a), s = sin(a);
        vec2 p = vec2(c * at.x - s * at.y, s * at.x + c * at.y) * exp(zoom * t) + run * t + middle;
        vec2 uv = p / size;
        if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0)
            sum += texture(source, uv);
    }
    fragColor = sum / float(STEPS) * qt_Opacity;
}
