// Folded paper: a grid of points, each a little off its place, joined up into
// triangles. The same as FolioGround draws.
float noise(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 corner(vec2 i, float cell) {
    return (i + 0.8 * (vec2(noise(i + 3.0), noise(i.yx + 57.0)) - 0.5)) * cell;
}
bool inside(vec2 p, vec2 a, vec2 b, vec2 c) {
    vec3 s = vec3((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x),
                  (c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x),
                  (a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x));
    return all(greaterThanEqual(s, vec3(0.0))) || all(lessThanEqual(s, vec3(0.0)));
}
// The triangle at p: its middle, and a number of its own.
void facet(vec2 p, float cell, out vec2 middle, out vec2 id) {
    const vec2 ways[9] = vec2[9](vec2(0, 0), vec2(-1, 0), vec2(0, -1), vec2(-1, -1), vec2(1, 0), vec2(0, 1), vec2(1, -1), vec2(-1, 1), vec2(1, 1));
    vec2 base = floor(p / cell);
    middle = p;
    id = base;
    for (int k = 0; k < 9; k++) {
        vec2 i = base + ways[k];
        vec2 a = corner(i, cell), b = corner(i + vec2(1, 0), cell), c = corner(i + vec2(0, 1), cell), d = corner(i + vec2(1, 1), cell);
        if (inside(p, a, b, c)) { middle = (a + b + c) / 3.0; id = i; return; }
        if (inside(p, b, d, c)) { middle = (b + d + c) / 3.0; id = i + 0.5; return; }
    }
}
