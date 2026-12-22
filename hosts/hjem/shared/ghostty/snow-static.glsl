#ifndef Y_IS_DOWN
#define Y_IS_DOWN 1
#endif

#ifndef LINEAR_COLOR
#define LINEAR_COLOR 0
#endif

// Set to 0 for frost-only (bottom rim + corner frost, zero snow grid checks).
#ifndef STATIC_SNOW
#define STATIC_SNOW 1
#endif

#if LINEAR_COLOR
vec3 linearToSrgb(vec3 linear) {
    vec3 clamped = max(linear, vec3(0.0));
    bvec3 cutoff = lessThanEqual(clamped, vec3(0.0031308));
    vec3 higher = pow(clamped, vec3(1.0 / 2.4)) * 1.055 - 0.055;
    vec3 lower = clamped * 12.92;
    return mix(higher, lower, cutoff);
}

vec3 srgbToLinear(vec3 srgb) {
    vec3 clamped = max(srgb, vec3(0.0));
    bvec3 cutoff = lessThanEqual(clamped, vec3(0.04045));
    vec3 higher = pow((clamped + 0.055) / 1.055, vec3(2.4));
    vec3 lower = clamped / 12.92;
    return mix(higher, lower, cutoff);
}
#endif

// Built for `custom-shader-animation = false`: zero iTime reads prevent
// jitter on typing/redraws and let Ghostty park CVDisplayLink while idle.
uint hash11u(int x, uint seed) {
    uint h = uint(x) * 374761393u + seed * 1442695041u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    return h ^ (h >> 16u);
}

uint hash21u(ivec2 p, uint seed) {
    uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + seed * 1442695041u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    return h ^ (h >> 16u);
}

float hash11f(int x, uint seed) {
    return float(hash11u(x, seed) >> 8u) * (1.0 / 16777216.0);
}

float hash21f(ivec2 p, uint seed) {
    return float(hash21u(p, seed) >> 8u) * (1.0 / 16777216.0);
}

float valueNoise1D(float x, uint seed) {
    float cellF = floor(x);
    int cell = int(cellF);
    float f = x - cellF;
    float u = f * f * (3.0 - 2.0 * f);
    return mix(hash11f(cell, seed), hash11f(cell + 1, seed), u);
}

float valueNoise(vec2 pos, uint seed) {
    vec2 cellF = floor(pos);
    ivec2 cell = ivec2(cellF);
    vec2 f = pos - cellF;
    vec2 u = f * f * (3.0 - 2.0 * f);

    float a = hash21f(cell, seed);
    float b = hash21f(cell + ivec2(1, 0), seed);
    float c = hash21f(cell + ivec2(0, 1), seed);
    float d = hash21f(cell + ivec2(1, 1), seed);

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

#if STATIC_SNOW
float staticCrystal(vec2 delta, float radius, float angle, float aaPad) {
    float c = cos(angle);
    float s = sin(angle);
    vec2 p = abs(vec2(c * delta.x - s * delta.y, s * delta.x + c * delta.y));
    const vec2 normal = vec2(-0.5, 0.8660254);
    p -= 2.0 * max(dot(p, normal), 0.0) * normal;
    p.y = abs(p.y);

    float width = max(0.75 * aaPad, radius * 0.065);
    float tipX = p.x - radius + width;
    float stem = (tipX > 0.0) ? length(vec2(tipX, p.y)) : p.y;
    float branch = max(abs(p.x - p.y - radius * 0.46) * 0.70710678, p.y - radius * 0.22);
    return 1.0 - smoothstep(width - aaPad, width + aaPad, min(stem, branch));
}

float staticSnowLayer(
    vec2 p,
    float cellSize,
    float invCellSize,
    float maxRadius,
    uint densityU,
    float invDensityF,
    uint seedU,
    float aaHalf,
    float aaPad,
    bool isCrystal
) {
    vec2 q = p * invCellSize;
    vec2 cellF = floor(q);
    uint h = hash21u(ivec2(cellF), seedU);
    if (h >= densityU) return 0.0;

    uint h2 = (h ^ 0x9E3779B9u) * 2246822519u;
    h2 ^= h2 >> 15u;
    h2 *= 3266489917u;
    h2 ^= h2 >> 16u;
    vec2 rnd = vec2(h2 & 0xFFFFu, h2 >> 16u) * (1.0 / 65536.0);

    float radius = maxRadius * (0.55 + 0.45 * (float(h) * invDensityF));
    float maxDist = radius + aaPad;

    vec2 delta = (q - cellF - 0.5 - (rnd - 0.5) * 0.56) * cellSize;
    float distSq = dot(delta, delta);
    if (distSq > maxDist * maxDist) return 0.0;

    float dist = sqrt(distSq);
    float flake = 1.0 - smoothstep(radius * 0.2 - aaHalf, radius + aaHalf, dist);
    if (isCrystal) {
        float angle = (rnd.x * 3.0 + rnd.y * 7.0) * 6.2831853;
        float arms = staticCrystal(delta, radius, angle, aaPad);
        flake = mix(flake, max(arms, 0.25 * flake), smoothstep(4.0, 7.0, radius));
    }
    return flake;
}
#endif

float frost(vec2 p, float resXScaled) {
    float edge = min(p.x, resXScaled - p.x);
    bool inRim = p.y < 12.0;
    if (!inRim && edge >= 240.0) return 0.0;

    vec2 cornerUv = vec2(edge * (1.0 / 240.0), p.y * (1.0 / 160.0));
    float cornerDistSq = dot(cornerUv, cornerUv);
    float corner = 0.0;
    if (cornerDistSq < 1.0) {
        float t = sqrt(cornerDistSq);
        corner = 1.0 - cornerDistSq * (3.0 - 2.0 * t);
    }

    float rim = 0.0;
    if (inRim) {
        float height = 2.0 + 3.5 * corner
            + 3.5 * valueNoise1D(p.x * (1.0 / 48.0), 101u)
            + 1.2 * valueNoise1D(p.x * (1.0 / 9.0), 211u);
        float depth = height - p.y;
        rim = 0.13 * smoothstep(-0.8, 0.8, depth)
            + 0.09 * (1.0 - smoothstep(0.0, 1.6, abs(depth)));
    }
    if (corner <= 0.0) return rim;

    float grain = hash21f(ivec2(floor(p)), 307u);
    float streak = valueNoise(vec2(p.x + p.y * 0.5, p.y) * (1.0 / 18.0), 409u);
    return rim + 0.16 * corner * mix(grain, streak, 0.55);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 invRes = 1.0 / iResolution.xy;
    float scale = clamp(iResolution.y * (1.0 / 800.0), 0.75, 4.0);
    float invScale = 1.0 / scale;
    float resXScaled = iResolution.x * invScale;
#if STATIC_SNOW
    float aaHalf = 0.5 * invScale;
    float aaPad = 0.6 * invScale;
#endif
#if LINEAR_COLOR
    vec3 bgLinear = srgbToLinear(iBackgroundColor);
#endif

    vec4 terminal = texture(iChannel0, fragCoord * invRes);
    float visibility;
    vec3 terminalSrgb;
#if LINEAR_COLOR
    vec3 linDiff = terminal.rgb - bgLinear;
    float linDiffSq = dot(linDiff, linDiff);
    bool deferredSrgb = false;
    if (linDiffSq <= 2.39e-6) {
        visibility = 1.0;
        deferredSrgb = linDiffSq > 1e-8;
        terminalSrgb = iBackgroundColor;
    } else if (linDiffSq >= 0.102) {
        fragColor = terminal;
        return;
    } else {
        terminalSrgb = linearToSrgb(terminal.rgb);
        vec3 diff = terminalSrgb - iBackgroundColor;
        float contrastSq = dot(diff, diff);
        if (contrastSq >= 0.0196) {
            fragColor = terminal;
            return;
        }
        visibility = (contrastSq <= 0.0004)
            ? 1.0
            : (1.0 - smoothstep(0.02, 0.14, sqrt(contrastSq)));
    }
#else
    terminalSrgb = terminal.rgb;
    vec3 diff = terminalSrgb - iBackgroundColor;
    float contrastSq = dot(diff, diff);
    if (contrastSq >= 0.0196) {
        fragColor = terminal;
        return;
    }
    visibility = (contrastSq <= 0.0004)
        ? 1.0
        : (1.0 - smoothstep(0.02, 0.14, sqrt(contrastSq)));
#endif

    vec2 pixel = fragCoord;
#if Y_IS_DOWN
    pixel.y = iResolution.y - pixel.y;
#endif
    vec2 p = pixel * invScale;

    float effectVal = (p.y < 160.0) ? frost(p, resXScaled) : 0.0;
#if STATIC_SNOW
    // Resting ambient dust (5.5% density) + sparse crystals (4.5% density).
    float dust = staticSnowLayer(
        p, 38.0, 1.0 / 38.0, 1.7, 236223201u, 1.0 / 236223201.0, 1u, aaHalf, aaPad, false
    );
    float crystals = staticSnowLayer(
        p, 112.0, 1.0 / 112.0, 9.5, 193273528u, 1.0 / 193273528.0, 3u, aaHalf, aaPad, true
    );
    effectVal += 0.24 * dust + 0.42 * crystals;
#endif

    float effect = min(effectVal, 0.85) * visibility;
    const vec3 frostColor = vec3(0.88, 0.94, 1.0);
#if LINEAR_COLOR
    if (effect <= 0.0) {
        fragColor = terminal;
        return;
    }
    if (deferredSrgb) {
        terminalSrgb = linearToSrgb(terminal.rgb);
    }
    fragColor = vec4(srgbToLinear(mix(terminalSrgb, frostColor, effect)), terminal.a);
#else
    fragColor = vec4(mix(terminalSrgb, frostColor, effect), terminal.a);
#endif
}
