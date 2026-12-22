#version 440
// A band along the curve FolioRibbon lays its letters on, soft at the edges.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 ink;
    float middle;
    float high1;
    float high2;
    float wave1;
    float wave2;
    float phase1;
    float phase2;
    float thick;
    float reach;
    float soft;
};
void main() {
    vec2 p = qt_TexCoord0 * size;
    float a = p.x * wave1 + phase1, b = p.x * wave2 + phase2;
    float y = middle + high1 * sin(a) + high2 * sin(b);
    float slope = high1 * wave1 * cos(a) + high2 * wave2 * cos(b);
    float d = abs(p.y - y) / sqrt(1.0 + slope * slope);
    float body = 1.0 - smoothstep(thick * 0.5 - 0.7, thick * 0.5 + 0.7, d);
    // Hairlines that run along either side.
    float line = 1.0 - smoothstep(0.4, 1.4, abs(d - thick * 0.62));
    float shown = smoothstep(0.0, soft, reach - p.x);
    // Shaded a little where it bends away.
    float shade = 1.0 - 0.10 * clamp(slope, -1.0, 1.0);
    vec4 c = vec4(ink.rgb * mix(1.0, shade, 0.6), 1.0) * ink.a;
    fragColor = c * max(body, line * 0.45) * shown * qt_Opacity;
}
