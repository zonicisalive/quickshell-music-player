#version 440
// Lines of speed for FolioRush: thin strokes running out from the middle, that
// leave a clear space where the words are.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 ink;
    vec2 middle;
    vec2 clear;
    float run;
    float seed;
};
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void main() {
    vec2 p = qt_TexCoord0 * size - middle;
    float r = length(p), reach = length(size) * 0.5;
    float turn = atan(p.y, p.x) / 6.2831853 + 0.5;
    float shown = 0.0;
    for (int i = 0; i < 2; i++) {
        float n = i == 0 ? 46.0 : 74.0;
        float at = turn * n, cell = floor(at);
        vec2 id = vec2(cell, seed * 3.0 + float(i) * 17.0);
        if (hash(id) < 0.25)
            continue;
        // Runs outwards, faster the further out it is.
        float far = log(max(r, 1.0) / reach) * 0.55;
        float s = fract(far - run * (0.7 + 0.7 * hash(id + 3.1)) + hash(id + 7.7));
        float len = 0.3 + 0.35 * hash(id + 5.3);
        float along = smoothstep(0.0, 0.02, s) * (1.0 - smoothstep(len * 0.35, len, s));
        float off = abs(at - cell - 0.5 - 0.25 * (hash(id + 9.9) - 0.5)) / n * 6.2831853 * r;
        float half_ = max(0.6, r / reach * size.y * 0.007 * (0.5 + hash(id + 2.2)));
        shown = max(shown, along * (1.0 - smoothstep(half_ - 0.6, half_ + 0.6, off)));
    }
    vec2 q = abs(p / clear);
    float away = pow(pow(q.x, 5.0) + pow(q.y, 5.0), 0.2);
    shown *= smoothstep(0.96, 1.2, away);
    fragColor = vec4(ink.rgb, 1.0) * ink.a * shown * 0.75 * qt_Opacity;
}
