// Directional motion blur driven by a velocity texture.
// Samples the scene along each pixel's estimated motion vector.

extern Image velocityTex;
extern float strength;          // multiplier on the velocity magnitude

const int SAMPLES = 12;

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc)
{
    vec2 vel = Texel(velocityTex, tc).rg * strength;

    // Cap the maximum blur distance (texcoord units)
    float len = length(vel);
    if (len > 0.08)
        vel *= 0.08 / len;

    // Skip blur when velocity is negligible
    if (len < 0.0005)
        return Texel(tex, tc) * color;

    vec4 result = vec4(0.0);
    for (int i = 0; i < SAMPLES; i++)
    {
        float t = float(i) / float(SAMPLES - 1) - 0.5;
        result += Texel(tex, tc + vel * t);
    }
    result /= float(SAMPLES);

    return result * color;
}
