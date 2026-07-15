// Magnification detection shader.
// Highlights any pixel where the texture is being stretched beyond 100%
// (i.e. less than 1 texel per screen pixel) by tinting it magenta.
//
// Uses screen-space partial derivatives of texture coordinates to determine
// the texel-to-pixel ratio.

#pragma language glsl3

extern float threshold;  // texel:pixel ratio below which to flag (default 0.95)
extern vec2 tex_dimensions;  // texture pixel dimensions, sent from Lua

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    // Sample the original texel
    vec4 texel = Texel(tex, texture_coords);

    // Compute how many texels span one screen pixel in each axis
    // texture_coords are 0..1, so multiply derivatives by texture pixel size
    vec2 dx = dFdx(texture_coords) * tex_dimensions;
    vec2 dy = dFdy(texture_coords) * tex_dimensions;

    // Texels-per-pixel: if < 1.0, the texture is being magnified (stretched)
    float texels_per_pixel = max(length(dx), length(dy));

    float thresh = threshold > 0.0 ? threshold : 0.95;

    if (texels_per_pixel > 0.0 && texels_per_pixel < thresh)
    {
        // Blend with magenta; intensity based on how much it's magnified
        float severity = 1.0 - clamp(texels_per_pixel / thresh, 0.0, 1.0);
        vec3 magenta = vec3(1.0, 0.0, 1.0);
        texel.rgb = mix(texel.rgb, magenta, severity * 2.0);
    }

    return texel * color;
}
