// Smoothed Lucas-Kanade optical flow estimation (5x5 Gaussian-weighted window).
// Compares current frame (tex) with previous frame to produce
// per-pixel motion vectors stored in RG channels (texcoord-space).
// Requires an rgba16f canvas so negative velocities survive.

extern Image prevFrame;
extern vec2  texelSize;   // 1.0 / resolution

// Sample luminance with a small 3x3 box pre-blur to suppress noise
float sampleLum(Image img, vec2 uv)
{
    vec3 lum = vec3(0.299, 0.587, 0.114);
    float sum = 0.0;
    sum += dot(Texel(img, uv).rgb, lum) * 4.0;
    sum += dot(Texel(img, uv + vec2( texelSize.x, 0.0)).rgb, lum) * 2.0;
    sum += dot(Texel(img, uv + vec2(-texelSize.x, 0.0)).rgb, lum) * 2.0;
    sum += dot(Texel(img, uv + vec2(0.0,  texelSize.y)).rgb, lum) * 2.0;
    sum += dot(Texel(img, uv + vec2(0.0, -texelSize.y)).rgb, lum) * 2.0;
    sum += dot(Texel(img, uv + vec2( texelSize.x,  texelSize.y)).rgb, lum);
    sum += dot(Texel(img, uv + vec2(-texelSize.x,  texelSize.y)).rgb, lum);
    sum += dot(Texel(img, uv + vec2( texelSize.x, -texelSize.y)).rgb, lum);
    sum += dot(Texel(img, uv + vec2(-texelSize.x, -texelSize.y)).rgb, lum);
    return sum / 16.0;
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc)
{
    float sumIxIx = 0.0;
    float sumIyIy = 0.0;
    float sumIxIy = 0.0;
    float sumIxIt = 0.0;
    float sumIyIt = 0.0;

    // 5x5 Gaussian-weighted Lucas-Kanade
    // Weights approximate a sigma ~1.2 Gaussian
    for (int dy = -2; dy <= 2; dy++)
    {
        for (int dx = -2; dx <= 2; dx++)
        {
            vec2 p = tc + vec2(float(dx), float(dy)) * texelSize;

            // Gaussian weight based on distance from centre
            float dist2 = float(dx * dx + dy * dy);
            float w = exp(-dist2 / 3.0); // sigma^2 = 1.5

            float curr = sampleLum(tex,       p);
            float prev = sampleLum(prevFrame, p);

            // Spatial gradients (central differences on pre-blurred luminance)
            float gR = sampleLum(tex, p + vec2(texelSize.x, 0.0));
            float gL = sampleLum(tex, p - vec2(texelSize.x, 0.0));
            float gD = sampleLum(tex, p + vec2(0.0, texelSize.y));
            float gU = sampleLum(tex, p - vec2(0.0, texelSize.y));

            float Ix = (gR - gL) * 0.5;
            float Iy = (gD - gU) * 0.5;
            float It = curr - prev;

            sumIxIx += w * Ix * Ix;
            sumIyIy += w * Iy * Iy;
            sumIxIy += w * Ix * Iy;
            sumIxIt += w * Ix * It;
            sumIyIt += w * Iy * It;
        }
    }

    // Solve the 2x2 structure-tensor system
    float det = sumIxIx * sumIyIy - sumIxIy * sumIxIy;
    float trace = sumIxIx + sumIyIy;
    vec2  vel = vec2(0.0);

    // Reject if:
    //  - determinant too small (flat region, no structure)
    //  - eigenvalue ratio too extreme (aperture problem: edge detected
    //    but motion direction along edge is ambiguous)
    float minEigen = 0.5 * (trace - sqrt(max(trace * trace - 4.0 * det, 0.0)));
    if (det > 0.001 && minEigen > 0.0005)
    {
        vel.x = -(sumIyIy * sumIxIt - sumIxIy * sumIyIt) / det;
        vel.y = -(sumIxIx * sumIyIt - sumIxIy * sumIxIt) / det;
    }

    // Clamp to avoid extreme outliers (in texel units)
    vel = clamp(vel, vec2(-6.0), vec2(6.0));

    // Store in texcoord-space
    vel *= texelSize;

    return vec4(vel, 0.0, 1.0);
}
