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

// Sin-free Dave Hoskins hashes to avoid precision banding on Apple Metal GPUs
float hash12(vec2 pos) {
    vec3 p3 = fract(vec3(pos.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec3 hash32(vec2 pos) {
    vec3 p3 = fract(vec3(pos.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xxy + p3.yzz) * p3.zyx);
}

float crystal(vec2 delta, float radius, float angle) {
    // Fold the six arms onto one axis so a single branch describes the crystal.
    float c = cos(angle);
    float s = sin(angle);
    vec2 p = abs(mat2(c, -s, s, c) * delta);
    const vec2 normal = vec2(-0.5, 0.8660254);
    p -= 2.0 * max(dot(p, normal), 0.0) * normal;
    p.y = abs(p.y);

    float width = max(0.45, radius * 0.065);
    float stem = length(vec2(max(p.x - radius + width, 0.0), p.y));
    float branch = max(abs(p.x - p.y - radius * 0.46) * 0.7071, p.y - radius * 0.22);
    return 1.0 - smoothstep(width - 0.6, width + 0.6, min(stem, branch));
}

float snowLayer(
    vec2 pixel,
    float cellSize,
    float cellsPerSecond,
    float maxRadius,
    float seed
) {
    vec2 q = pixel / cellSize;
    q.x -= 0.32 * sin(iTime * 0.41) + 0.13 * sin(iTime * 0.73 + seed);

    // Use the golden ratio to vary neighboring columns' fall speeds.
    float column = fract(floor(q.x) * 0.618034 + seed);
    q.y += iTime * cellsPerSecond * mix(0.78, 1.22, column);

    // The density test uses a separate hash component to keep positions uniform.
    const float density = 0.075;
    vec3 rnd = hash32(floor(q) + seed * 19.37);
    if (rnd.z >= density) return 0.0;

    float phase = (rnd.x * 3.0 + rnd.y * 7.0) * 6.2831853;
    vec2 offset = (rnd.xy - 0.5) * vec2(0.48, 0.64);
    offset.x += 0.10 * sin(iTime * (0.7 + rnd.y) + phase);
    vec2 delta = (fract(q) - 0.5 - offset) * cellSize;
    float radius = maxRadius * mix(0.55, 1.0, rnd.z / density);
    float dist = length(delta);
    if (dist > radius + 0.6) return 0.0;

    float flake = 1.0 - smoothstep(radius * 0.2 - 0.5, radius + 0.5, dist);
    if (radius > 4.0) {
        float angle = phase + iTime * (rnd.y - 0.5) * 0.6;
        float arms = crystal(delta, radius, angle);
        flake = mix(flake, max(arms, 0.25 * flake), smoothstep(4.0, 7.0, radius));
    }

    float twinkle = 0.82 + 0.18 * sin(iTime * (1.2 + rnd.y) + phase);
    return flake * twinkle;
}

float valueNoise(vec2 pos) {
    vec2 cell = floor(pos);
    vec2 frac = fract(pos);
    vec2 smoothFrac = frac * frac * (3.0 - 2.0 * frac);

    float a = hash12(cell);
    float b = hash12(cell + vec2(1.0, 0.0));
    float c = hash12(cell + vec2(0.0, 1.0));
    float d = hash12(cell + vec2(1.0, 1.0));

    return mix(mix(a, b, smoothFrac.x), mix(c, d, smoothFrac.x), smoothFrac.y);
}

float frost(vec2 pixel, float scale) {
    vec2 p = pixel / scale;
    float edge = min(pixel.x, iResolution.x - pixel.x) / scale;
    float distanceToCorner = length(vec2(edge, p.y) / vec2(240.0, 160.0));
    float corner = 1.0 - smoothstep(0.0, 1.0, distanceToCorner);

    float rim = 0.0;
    if (p.y < 12.0) {
        float height = 2.0 + 3.5 * corner
            + 3.5 * valueNoise(vec2(p.x / 48.0, 0.5))
            + 1.2 * valueNoise(vec2(p.x / 9.0, 1.5));
        float depth = height - p.y;
        rim = 0.13 * smoothstep(-0.8, 0.8, depth)
            + 0.09 * (1.0 - smoothstep(0.0, 1.6, abs(depth)));
    }
    if (corner == 0.0) return rim;

    float grain = hash12(floor(pixel));
    float streak = valueNoise(vec2(p.x + p.y * 0.5, p.y) / 18.0);
    return rim + 0.16 * corner * mix(grain, streak, 0.55);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 terminal = texture(iChannel0, fragCoord / iResolution.xy);
#if LINEAR_COLOR
    vec3 terminalSrgb = linearToSrgb(terminal.rgb);
#else
    vec3 terminalSrgb = terminal.rgb;
#endif
    float contrast = length(terminalSrgb - iBackgroundColor);
    float visibility = 1.0 - smoothstep(0.02, 0.14, contrast);
    if (visibility == 0.0) {
        fragColor = terminal;
        return;
    }

    // Work in bottom-up pixels without flipping the terminal texture.
    vec2 pixel = fragCoord;
#if Y_IS_DOWN
    pixel.y = iResolution.y - pixel.y;
#endif
    float scale = clamp(iResolution.y / 800.0, 0.75, 2.0);
    float dust = snowLayer(pixel, 26.0 * scale, 0.32, 1.6 * scale, 1.0);
    float flakes = snowLayer(pixel, 50.0 * scale, 0.46, 3.5 * scale, 2.7);
    float crystals = snowLayer(pixel, 96.0 * scale, 0.56, 10.5 * scale, 5.3);

    float snow = 0.32 * dust + 0.50 * flakes + 0.72 * crystals;
    float effect = min(snow + frost(pixel, scale), 0.85) * visibility;
    vec3 frostColor = vec3(0.88, 0.94, 1.0);
    vec3 blended = mix(terminalSrgb, frostColor, effect);
#if LINEAR_COLOR
    blended = srgbToLinear(blended);
#endif
    fragColor = vec4(blended, terminal.a);
}
