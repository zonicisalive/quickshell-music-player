#version 440
// The album cover printed in one ink: dots on a slanted screen, larger where
// the page should be more inked. Built with:
//   /usr/lib/qt6/bin/qsb --qt6 -o halftone.qsb halftone.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;
    vec2 size;      // of the item, in pixels
    float cell;     // screen pitch, in pixels
    float inverse;  // 1 when the ink is lighter than the paper
    float reveal;   // 0..1, dots grow in from the left, or the middle
    float pulse;    // 0..1 on a beat
    float disc;     // 1 cuts a circle, with a hole, out of the print
    float bars;     // number of upright bars the picture is cut into, 0 for none
    float shift;    // how far neighbouring bars have slid apart
    float turn;     // turns the picture, in radians
    float zoom;
};
layout(binding = 1) uniform sampler2D source;

vec2 spin(vec2 p, float a) {
    float c = cos(a), s = sin(a);
    return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    // The dot this pixel could belong to.
    vec2 grid = spin(px, 0.38) / cell;
    vec2 middle = spin((floor(grid) + 0.5) * cell, -0.38);
    vec2 at = middle / size;

    // Cover the item with the square picture, turned and zoomed on its middle.
    vec2 uv = spin((middle - size * 0.5) / max(size.x, size.y), -turn) / zoom + 0.5;
    if (bars > 0.5) {
        float bar = floor(at.x * bars);
        uv.y += shift * (mod(bar, 2.0) * 2.0 - 1.0) * (0.6 + 0.4 * sin(bar * 1.7));
        uv.y = abs(mod(uv.y + 1.0, 2.0) - 1.0);
    }
    vec3 c = texture(source, clamp(uv, 0.002, 0.998)).rgb;
    float light = clamp((dot(c, vec3(0.299, 0.587, 0.114)) - 0.5) * 1.35 + 0.5, 0.0, 1.0);
    float amount = mix(1.0 - light, light, inverse);

    float order = mix(at.x, length((middle - size * 0.5) / (min(size.x, size.y) * 0.5)), disc);
    float grown = clamp(reveal * 2.2 - order * 1.2, 0.0, 1.0);
    // Dots touch at 0.5 and close up at 0.72.
    // Not quite closed, so a dark cover still reads as print.
    float r = sqrt(amount) * 0.62 * grown * (1.0 + 0.16 * pulse);
    float away = length(fract(grid) - 0.5);
    float edge = 0.75 / cell;
    float dotAlpha = smoothstep(r + edge, r - edge, away) * step(0.04, r);

    if (disc > 0.5) {
        float d = length(px - size * 0.5) / (min(size.x, size.y) * 0.5);
        float soft = 1.5 / min(size.x, size.y);
        dotAlpha *= smoothstep(1.0, 1.0 - soft * 2.0, d) * smoothstep(0.15, 0.15 + soft * 2.0, d);
    }
    if (bars > 0.5) {
        float inBar = fract(qt_TexCoord0.x * bars) * size.x / bars;
        dotAlpha *= step(size.x / bars * 0.05, inBar);
    }
    fragColor = vec4(ink.rgb, 1.0) * dotAlpha * ink.a * qt_Opacity;
}
