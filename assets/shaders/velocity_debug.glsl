// Visualize a velocity buffer (rgba16f) as colour.
// R channel → red/cyan for horizontal motion
// G channel → green/magenta for vertical motion
// Brightness = speed magnitude

extern float scale;  // display amplification (e.g. 50..200)

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc)
{
    vec2 vel = Texel(tex, tc).rg * scale;

    // Map velocity components to colour:
    //   positive X → red,   negative X → cyan
    //   positive Y → green, negative Y → magenta
    float r = max(vel.x, 0.0) + max(-vel.y, 0.0);
    float g = max(vel.y, 0.0) + max(-vel.x, 0.0);
    float b = max(-vel.x, 0.0) + max(-vel.y, 0.0);

    // Add a grey base so static areas aren't pure black
    float base = 0.08;
    return vec4(r + base, g + base, b + base, 1.0) * color;
}
