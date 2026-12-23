#version 440
// The lenses of FolioLens, one a mode. Each says where to look instead of here,
// by how much it is felt at this spot; at none, what is seen is the plain line.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 eye;
    int mode;
    float stay;
    float come;
    float em;
    float time;
    vec4 accent;
    vec2 other;
    float roam;
};
layout(binding = 1) uniform sampler2D source;

// Without a sine, which older graphics chips are slow at.
float hash(vec2 p) {
    vec3 q = fract(p.xyx * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec4 at(vec2 p) {
    vec2 uv = p / size;
    vec2 in_ = step(vec2(0.0), uv) * step(uv, vec2(1.0));
    return textureLod(source, uv, 0.0) * in_.x * in_.y;
}

void main() {
    vec2 p = qt_TexCoord0 * size, d = p - eye;
    float r = length(d), near = exp(-r * r / (em * em * 3.2));
    vec2 e = p - other;
    float q2 = length(e), there_ = roam * exp(-q2 * q2 / (em * em * 1.5));
    // How much is felt here of the newest word, and of the lens wandering about.
    float here = come * near + there_;
    float a = stay + here;
    vec4 c;
    if (mode == 0) {            // water
        vec2 w = vec2(sin(p.y / em * 5.0 + time * 2.3) + 0.5 * sin(p.y / em * 11.0 - time * 3.1),
                      cos(p.x / em * 4.0 + time * 1.9));
        // Rings running out from the newest word.
        float ring = sin(r / em * 9.0 - time * 14.0) * come * near;
        c = at(p + w * em * 0.055 * a + (r > 1.0 ? d / r : vec2(0.0)) * ring * em * 0.05);
    } else if (mode == 1) {     // twist
        float turn = 2.2 * come * exp(-r * r / (em * em * 1.3)) + stay * 1.4 * sin(time * 0.8) * exp(-r * r / (em * em * 9.0));
        float s = sin(turn), k = cos(turn);
        vec2 to = eye + mat2(k, s, -s, k) * d;
        float turn2 = 1.6 * there_ * sin(time * 1.3), s2 = sin(turn2), k2 = cos(turn2);
        c = at(turn2 == 0.0 ? to : to - e + mat2(k2, s2, -s2, k2) * e);
    } else if (mode == 2) {     // bubble
        float R = em * 1.25, q = r / R;
        float pull = q < 1.0 ? mix(1.0, 0.7 + 0.3 * q * q, min(1.0, stay)) : 1.0;
        c = at(eye + d * pull);
        // A thin rim, brighter on one side.
        float rim = smoothstep(0.022, 0.0, abs(q - 1.0)) * (0.16 + 0.2 * max(0.0, dot(d / max(r, 1.0), vec2(-0.7, -0.7))));
        c += accent * rim * (1.0 - c.a) * min(1.0, stay);
    } else if (mode == 3) {     // fluted glass
        float w = em * 0.2, f = fract(p.x / w) - 0.5;
        c = at(p + vec2(f * w * 3.4 * a, 0.0));
        c *= 1.0 - 0.35 * min(1.0, a) * smoothstep(0.3, 0.5, abs(f));
    } else if (mode == 4) {     // melt
        float drip = noise(vec2(p.x / em * 5.0, 3.0)) * 0.75 + noise(vec2(p.x / em * 13.0, 9.0)) * 0.25;
        float fall = min(1.0, a) * drip * em * 0.9;
        // Letters hang down in strands.
        float along = max(clamp((p.y - eye.y) / em + 0.5, 0.0, 1.0) * step(there_, come * near), clamp(e.y / em + 0.6, 0.0, 1.0) * step(come * near, there_));
        c = at(p - vec2(0.0, fall * along));
    } else if (mode == 5) {     // mosaic
        float cell = max(1.0, em * 0.2 * min(1.0, a));
        c = cell < 1.5 ? at(p) : at((floor(p / cell) + 0.5) * cell);
    } else if (mode == 6) {     // dots
        float cell = em * 0.085;
        mat2 turn = mat2(0.866, 0.5, -0.5, 0.866);
        vec2 q = turn * p / cell, mid = (floor(q) + 0.5) * cell * turn;
        vec4 there = at(mid);
        float dot_ = smoothstep(0.08, -0.08, length(fract(q) - 0.5) - 0.62 * sqrt(there.a));
        c = mix(at(p), there / max(there.a, 0.001) * dot_ * step(0.02, there.a), smoothstep(0.05, 0.5, a));
    } else if (mode == 7) {     // slits
        float band = floor(p.y / (em * 0.085));
        float way = hash(vec2(band, 5.0)) - 0.5;
        c = at(p + vec2(way * em * (here * 1.7 + stay * sin(time * 1.4 + way * 20.0)), 0.0));
    } else if (mode == 8) {     // bleed
        float wide = em * 0.05 * (0.25 + min(1.2, a));
        vec4 sum = at(p) * 2.0;
        float rough = noise(p / em * 9.0);
        for (int i = 0; i < 8; i++) {
            float t = float(i) * 0.7853982;
            sum += at(p + vec2(cos(t), sin(t)) * wide * (0.6 + 0.8 * fract(rough * 2.0 + float(i) * 0.381966)));
        }
        sum /= 10.0;
        float edge = 0.5 - 0.32 * min(1.0, a) * (0.4 + noise(p / em * 14.0));
        float inked = smoothstep(edge - 0.1, edge + 0.1, sum.a);
        c = mix(at(p), sum / max(sum.a, 0.001) * inked, smoothstep(0.02, 0.3, a));
    } else if (mode == 9) {     // flag
        float free = 0.25 + 0.75 * p.x / size.x;
        float phase = p.x / em * 1.5 - time * 2.6 + p.y / em * 0.35;
        c = at(p + vec2(cos(phase * 0.8) * 0.05, sin(phase) * 0.14) * em * a * free);
        c *= 1.0 - 0.14 * min(1.0, a) * free * (0.5 + 0.5 * cos(phase));
    } else if (mode == 10) {    // trails
        c = at(p);
        for (int i = 1; i < 7; i++) {
            float far = float(i) * em * (0.05 * stay + 0.22 * here);
            vec4 more = at(p + vec2(far, far * 0.35)) * (0.42 * (1.0 - float(i) / 7.0));
            c += more * (1.0 - c.a);
        }
    } else {                    // fringe
        float far = em * (0.035 * stay * 2.0 + 0.16 * here);
        vec4 mid = at(p), one = at(p + vec2(far, far * 0.3)), two = at(p - vec2(far, far * 0.3));
        vec4 back = accent * one.a * 0.85;
        back += two * 0.45 * (1.0 - back.a);
        c = mid + back * (1.0 - mid.a);
    }
    fragColor = c * qt_Opacity;
}
