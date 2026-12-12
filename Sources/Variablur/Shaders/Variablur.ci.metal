//
//  Variablur.ci.metal
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#include <metal_stdlib>
#include <CoreImage/CoreImage.h>

using namespace metal;

static inline float variablur_clamp01(float value)
{
    return clamp(value, 0.0f, 1.0f);
}

static inline float variablur_sample_cubic(float a1, float a2, float t)
{
    float invT = 1.0f - t;
    return 3.0f * invT * invT * t * a1 + 3.0f * invT * t * t * a2 + t * t * t;
}

static inline float variablur_sample_cubic_derivative(float a1, float a2, float t)
{
    float invT = 1.0f - t;
    return 3.0f * invT * invT * a1
        + 6.0f * invT * t * (a2 - a1)
        + 3.0f * t * t * (1.0f - a2);
}

static inline float variablur_curve(float x, float x1, float y1, float x2, float y2)
{
    // Only pixels inside the fade need the Bézier solver.
    if (x == 0.0f || x == 1.0f) {
        return x;
    }

    const float tolerance = 0.0001f;
    float t = x;

    // Keep the Newton steps uniform. A flat slope leaves t unchanged.
    #pragma unroll
    for (int i = 0; i < 5; i++) {
        float error = variablur_sample_cubic(x1, x2, t) - x;
        float derivative = variablur_sample_cubic_derivative(x1, x2, t);
        if (abs(derivative) >= tolerance) {
            t = variablur_clamp01(t - error / derivative);
        }
    }

    // Most pixels converge without entering the bisection loop.
    float currentX = variablur_sample_cubic(x1, x2, t);
    if (abs(currentX - x) >= tolerance) {
        float low = 0.0f;
        float high = 1.0f;
        for (int i = 0; i < 5; i++) {
            if (currentX < x) {
                low = t;
            } else {
                high = t;
            }
            t = (low + high) * 0.5f;
            currentX = variablur_sample_cubic(x1, x2, t);
            if (abs(currentX - x) < tolerance) {
                break;
            }
        }
    }

    // Preserve the original cubic's rounding at mask quantization boundaries.
    float invT = 1.0f - t;
    float controls = fma(t * y1, invT, t * t * y2);
    return variablur_clamp01(fma(3.0f * invT, controls, t * t * t));
}

static inline half4 variablur_mask(
    float progress,
    float curveMode,
    float s0,
    float s1,
    float s2,
    float s3,
    float s4,
    float s5,
    float s6,
    float s7,
    float s8
) {
    float x = variablur_clamp01(progress);
    if (curveMode < 0.5f) {
        return half4(variablur_curve(x, s0, s1, s2, s3));
    }

    float scaled = x * 8.0f;
    int index = min(int(scaled), 7);

    // Each half spans four intervals. Narrow its five samples to the adjacent
    // pair using the low two index bits, without a dynamically indexed array.
    float4 block = x < 0.5f ? float4(s0, s1, s2, s3) : float4(s4, s5, s6, s7);
    float last = x < 0.5f ? s4 : s8;
    float3 triple = (index & 2) ? float3(block.zw, last) : block.xyz;
    float2 pair = (index & 1) ? triple.yz : triple.xy;
    return half4(mix(pair.x, pair.y, scaled - float(index)));
}

static inline float variablur_rounded_box_sdf(float2 point, float2 halfSize, float radius)
{
    float2 delta = abs(point) - (halfSize - radius);
    float outside = length(max(delta, float2(0.0f)));
    float inside = min(max(delta.x, delta.y), 0.0f);
    return outside + inside - radius;
}

extern "C" { namespace coreimage {

half4 variablurAllMask(
    float width,
    float height,
    float cornerRadius,
    float fadeWidth,
    float curveMode,
    float c0,
    float c1,
    float c2,
    float c3,
    float c4,
    float c5,
    float c6,
    float c7,
    float c8,
    coreimage::destination dest
) {
    float2 halfSize = float2(width, height) * 0.5f;
    float2 point = dest.coord() + float2(0.5f) - halfSize;
    float distance = variablur_rounded_box_sdf(point, halfSize, cornerRadius);
    float progress = 1.0f + distance / fadeWidth;
    return variablur_mask(progress, curveMode, c0, c1, c2, c3, c4, c5, c6, c7, c8);
}

half4 variablurDirectionalMask(
    float startX,
    float startY,
    float endX,
    float endY,
    float fadeLength,
    float curveMode,
    float c0,
    float c1,
    float c2,
    float c3,
    float c4,
    float c5,
    float c6,
    float c7,
    float c8,
    coreimage::destination dest
) {
    float2 start = float2(startX, startY);
    float2 end = float2(endX, endY);
    float2 direction = end - start;
    float lengthSquared = dot(direction, direction);

    if (lengthSquared < 0.0001f) {
        direction = float2(0.0f, -1.0f);
        lengthSquared = 1.0f;
    }

    float vectorLength = sqrt(lengthSquared);
    float2 normal = direction / vectorLength;
    float along = dot(dest.coord() + float2(0.5f) - start, normal);
    float awayFromStart = variablur_clamp01(along / fadeLength);
    return variablur_mask(1.0f - awayFromStart, curveMode, c0, c1, c2, c3, c4, c5, c6, c7, c8);
}

}}
