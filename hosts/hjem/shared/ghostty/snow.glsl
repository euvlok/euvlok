#ifndef Y_IS_DOWN
#define Y_IS_DOWN 1
#endif

#ifndef LINEAR_COLOR
#define LINEAR_COLOR 0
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

// Integer xxHash32-style cell hashes avoid FP32 banding on Apple Metal GPUs.
// Convert signed floor() coordinates through int/ivec2 first (uvec2(neg) is UB).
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

float crystal(vec2 delta, float radius, float angle, float aaPad) {
    // Fold all six arms onto one half-axis to evaluate a single branch.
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

float snowLayer(
    vec2 p,
    float cellSize,
    float invCellSize,
    float windX,
    float fallDist,
    float maxRadius,
    float seedF,
    uint seedU,
    float aaHalf,
    float aaPad,
    bool isCrystal
) {
    // 0.075 * 2^32 = 322122547; integer gate rejects 92.5% empty cells early.
    const uint DENSITY_U = 322122547u;

    vec2 q = p * invCellSize;
    q.x -= windX;

    // Golden-ratio column speed variation; reuse colIdx in the cell hash.
    float colF = floor(q.x);
    int colIdx = int(colF);
    float column = fract(colF * 0.618034 + seedF);
    q.y += fallDist * (0.78 + 0.44 * column);

    float rowF = floor(q.y);
    uint h = hash21u(ivec2(colIdx, int(rowF)), seedU);
    if (h >= DENSITY_U) return 0.0;

    // Derive rnd.xy only for the 7.5% occupied cells.
    uint h2 = (h ^ 0x9E3779B9u) * 2246822519u;
    h2 ^= h2 >> 15u;
    h2 *= 3266489917u;
    h2 ^= h2 >> 16u;
    vec2 rnd = vec2(h2 & 0xFFFFu, h2 >> 16u) * (1.0 / 65536.0);

    float rndZNorm = float(h) * (1.0 / 322122547.0);
    float radius = maxRadius * (0.55 + 0.45 * rndZNorm);
    float maxDist = radius + aaPad;

    // Coarse Y and X bounds reject ~95% of occupied-cell pixels before sin/sqrt.
    vec2 cellFrac = q - vec2(colF, rowF) - 0.5;
    float deltaY = (cellFrac.y - (rnd.y - 0.5) * 0.64) * cellSize;
    if (abs(deltaY) > maxDist) return 0.0;

    float baseDeltaX = (cellFrac.x - (rnd.x - 0.5) * 0.48) * cellSize;
    float swayAmp = 0.10 * cellSize;
    if (abs(baseDeltaX) > maxDist + swayAmp) return 0.0;

    float phase = (rnd.x * 3.0 + rnd.y * 7.0) * 6.2831853;
    float deltaX = baseDeltaX - swayAmp * sin(iTime * (0.7 + rnd.y) + phase);
    float distSq = deltaX * deltaX + deltaY * deltaY;
    if (distSq > maxDist * maxDist) return 0.0;

    float dist = sqrt(distSq);
    float flake = 1.0 - smoothstep(radius * 0.2 - aaHalf, radius + aaHalf, dist);
    if (isCrystal) {
        float angle = phase + iTime * (rnd.y - 0.5) * 0.6;
        float arms = crystal(vec2(deltaX, deltaY), radius, angle, aaPad);
        flake = mix(flake, max(arms, 0.25 * flake), smoothstep(4.0, 7.0, radius));
    }

    float twinkle = 0.82 + 0.18 * sin(iTime * (1.2 + rnd.y) + phase);
    return flake * twinkle;
}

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

    // Logical-pixel grain stays visible and alias-free at 4K/5K HiDPI.
    float grain = hash21f(ivec2(floor(p)), 307u);
    float streak = valueNoise(vec2(p.x + p.y * 0.5, p.y) * (1.0 / 18.0), 409u);
    return rim + 0.16 * corner * mix(grain, streak, 0.55);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    // Hoist uniform math before any branch so Metal moves it to the preamble.
    vec2 invRes = 1.0 / iResolution.xy;
    float scale = clamp(iResolution.y * (1.0 / 800.0), 0.75, 4.0);
    float invScale = 1.0 / scale;
    float resXScaled = iResolution.x * invScale;
    float aaHalf = 0.5 * invScale;
    float aaPad = 0.6 * invScale;

    float windBase = 0.32 * sin(iTime * 0.41);
    float tWind = iTime * 0.73;
    float wind0 = windBase + 0.13 * sin(tWind + 1.0);
    float wind1 = windBase + 0.13 * sin(tWind + 2.7);
    float wind2 = windBase + 0.13 * sin(tWind + 5.3);
    // Wrap fall distance at 65536 cells (~32h) to prevent multi-day FP32 drift.
    float fall0 = fract(iTime * (0.32 / 65536.0)) * 65536.0;
    float fall1 = fract(iTime * (0.46 / 65536.0)) * 65536.0;
    float fall2 = fract(iTime * (0.56 / 65536.0)) * 65536.0;
#if LINEAR_COLOR
    vec3 bgLinear = srgbToLinear(iBackgroundColor);
#endif

    vec4 terminal = texture(iChannel0, fragCoord * invRes);
    float visibility;
    vec3 terminalSrgb;
#if LINEAR_COLOR
    // Max slope of linearToSrgb is 12.92, so ||linDiff||^2 <= 2.39e-6 -> vis=1.
    vec3 linDiff = terminal.rgb - bgLinear;
    float linDiffSq = dot(linDiff, linDiff);
    bool deferredSrgb = false;
    if (linDiffSq <= 2.39e-6) {
        visibility = 1.0;
        deferredSrgb = linDiffSq > 1e-8;
        terminalSrgb = iBackgroundColor;
    } else if (linDiffSq >= 0.102) {
        // Min slope on [0, 1] is 0.4396, guaranteeing sRGB contrast >= 0.14.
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

    // Work in bottom-up logical pixels without flipping the terminal texture.
    vec2 pixel = fragCoord;
#if Y_IS_DOWN
    pixel.y = iResolution.y - pixel.y;
#endif
    vec2 p = pixel * invScale;

    float dust = snowLayer(p, 26.0, 1.0 / 26.0, wind0, fall0, 1.6, 1.0, 1u, aaHalf, aaPad, false);
    float flakes = snowLayer(p, 50.0, 1.0 / 50.0, wind1, fall1, 3.5, 2.7, 2u, aaHalf, aaPad, false);
    float crystals = snowLayer(p, 96.0, 1.0 / 96.0, wind2, fall2, 10.5, 5.3, 3u, aaHalf, aaPad, true);

    // Row-coherent guard skips frost() on the top 80-89% of the viewport.
    float frostVal = (p.y < 160.0) ? frost(p, resXScaled) : 0.0;
    float snow = 0.32 * dust + 0.50 * flakes + 0.72 * crystals;
    float effect = min(snow + frostVal, 0.85) * visibility;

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
