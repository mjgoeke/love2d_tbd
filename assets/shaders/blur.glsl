// Gaussian blur shader (single-axis).
// Set `direction` to (1,0) for horizontal, (0,1) for vertical.
// `resolution` is the pixel dimensions of the source texture.

extern vec2 direction;   // e.g. vec2(1.0, 0.0) or vec2(0.0, 1.0)
extern vec2 resolution;  // e.g. vec2(320.0, 180.0)

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc)
{
    vec2 pixel = direction / resolution;

    // 9-tap Gaussian weights (sigma ~2.5)
    vec4 sum = vec4(0.0);
    sum += Texel(tex, tc - 4.0 * pixel) * 0.0162;
    sum += Texel(tex, tc - 3.0 * pixel) * 0.0540;
    sum += Texel(tex, tc - 2.0 * pixel) * 0.1218;
    sum += Texel(tex, tc - 1.0 * pixel) * 0.1965;
    sum += Texel(tex, tc)               * 0.2270;
    sum += Texel(tex, tc + 1.0 * pixel) * 0.1965;
    sum += Texel(tex, tc + 2.0 * pixel) * 0.1218;
    sum += Texel(tex, tc + 3.0 * pixel) * 0.0540;
    sum += Texel(tex, tc + 4.0 * pixel) * 0.0162;

    return sum * color;
}
