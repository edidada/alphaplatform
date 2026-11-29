#ifndef HELPER_FUNCTION
#define HELPER_FUNCTION

uint tea(uint val0, uint val1) {
    uint v0 = val0;
    uint v1 = val1;
    uint s0 = 0;

    for (uint n = 0; n < 16; n++) {
        s0 += 0x9e3779b9;
        v0 += ((v1 << 4) + 0xa341316c) ^ (v1 + s0) ^ ((v1 >> 5) + 0xc8013ea4);
        v1 += ((v0 << 4) + 0xad90777d) ^ (v0 + s0) ^ ((v0 >> 5) + 0x7e95761e);
    }

    return v0;
}

// Generate a random unsigned int in [0, 2^24) given the previous RNG state
// using the Numerical Recipes linear congruential generator
uint lcg(inout uint prev) {
    uint LCG_A = 1664525u;
    uint LCG_C = 1013904223u;
    prev       = (LCG_A * prev + LCG_C);
    return prev & 0x00FFFFFF;
}

// Generate a random float in [0, 1) given the previous RNG state
float rnd(inout uint prev) {
    return (float(lcg(prev)) / float(0x01000000));
}

vec3 GetColorFromHash32(uint hash) {
    vec3 color;
    color.x = ((hash >> 0) & 0x3ff) / 1023.0f;
    color.y = ((hash >> 11) & 0x7ff) / 2047.0f;
    color.z = ((hash >> 22) & 0x7ff) / 2047.0f;

    return color;
}

uint HashJenkins32(uint a) {
    a = (a + 0x7ed55d16) + (a << 12);
    a = (a ^ 0xc761c23c) ^ (a >> 19);
    a = (a + 0x165667b1) + (a << 5);
    a = (a + 0xd3a2646c) ^ (a << 9);
    a = (a + 0xfd7046c5) + (a << 3);
    a = (a ^ 0xb55a4f09) ^ (a >> 16);
    return a;
}

//-------------------------------------------------------------------------------------------------
// Sampling
//-------------------------------------------------------------------------------------------------

uint UniformSampleArray(float xi, uint num) {
    return uint(clamp(floor(xi * num), 0, num - 1));
}

uint UniformSampleArray(float xi, uint l, uint r) {
    uint num = r - l + 1;
    return int(clamp(floor(xi * num), 0, num - 1)) + l;
}

vec3 UniformSampleSphere(float u1, float u2) {
    float z         = 1.f - 2.f * u1;
    float sin_theta = sqrt(max(0.f, 1.f - z * z));
    float phi       = 2.f * M_PIf * u2;
    return vec3(sin_theta * cos(phi), sin_theta * sin(phi), z);
}

vec3 CosineSampleHemisphere(float u1, float u2) {
    vec3  p         = vec3(0.f);
    float sin_theta = sqrt(u1);
    float phi       = 2.0f * M_PIf * u2;
    p.x             = sin_theta * cos(phi);
    p.y             = sin_theta * sin(phi);
    p.z             = sqrt(max(0.f, 1.f - sin_theta * sin_theta));
    return p;
}

float CosineSampleHemispherePdf(vec3 v) {
    return v.z > 0.f ? M_1_PIf * v.z : 0.f;
}

vec3 UniformSampleHemisphere(float u1, float u2) {
    vec3  p         = vec3(0.f);
    float z         = 1.f - 2.f * u1;
    float sin_theta = sqrt(max(0.f, 1.f - z * z));
    float phi       = 2.0f * M_PIf * u2;
    p.x             = sin_theta * cos(phi);
    p.y             = sin_theta * sin(phi);
    p.z             = abs(z);
    return p;
}
float UniformSampleHemispherePdf(vec3 v) {
    return v.z > 0.f ? M_1_PIf * 0.5f : 0.f;
}

vec3 UniformSampleTriangle(float u1, float u2) {
    float sqrt_u1 = sqrt(u1);
    return vec3(1.f - sqrt_u1, sqrt_u1 * (1.f - u2), u2 * sqrt_u1);
}

mat3 BuildTangentSpaceTBN(in vec3 normal) {
    // Choose a helper vector for the cross product
    vec3 helper = abs(normal.x) > 0.99 ? vec3(0, 0, 1) : vec3(1, 0, 0);

    // Generate vectors
    vec3 tangent  = normalize(cross(normal, helper));
    vec3 binormal = normalize(cross(normal, tangent));
    return mat3(tangent, binormal, normal);
}

void BuildONB(vec3 N, out vec3 b1, out vec3 b2) {
    float NzSign = abs(N.z) < Epsilon ? 1.f : sign(N.z);
    float a      = -1.f / (NzSign + N.z);
    float b      = N.x * N.y * a;
    b1           = vec3(1.f + NzSign * N.x * N.x * a, NzSign * b, -NzSign * N.x);
    b2           = vec3(b, NzSign + N.y * N.y * a, -N.y);
}

vec3 ToLocal(vec3 v, vec3 N, vec3 b1, vec3 b2) { return vec3(dot(v, b1), dot(v, b2), dot(v, N)); }
vec3 ToLocal(vec3 v, vec3 N) {
    vec3 b1;
    vec3 b2;
    BuildONB(N, b1, b2);
    return ToLocal(v, N, b1, b2);
}

vec3 ToWorld(vec3 v, vec3 N, vec3 b1, vec3 b2) { return b1 * v.x + b2 * v.y + N * v.z; }
vec3 ToWorld(vec3 v, vec3 N) {
    vec3 b1;
    vec3 b2;
    BuildONB(N, b1, b2);
    return ToWorld(v, N, b1, b2);
}

bool IsValid(float v) {
    return !(isinf(v) || isnan(v));
}

bool IsValid(vec2 v) {
    return IsValid(v.x) && IsValid(v.y);
}

bool IsValid(vec3 v) {
    return IsValid(v.x) && IsValid(v.y) && IsValid(v.z);
}

bool IsValid(vec4 v) {
    return IsValid(v.x) && IsValid(v.y) && IsValid(v.z) && IsValid(v.w);
}

bool IsZero(float v) {
    return abs(v) < Epsilon;
}

bool IsZero(vec2 v) {
    return IsZero(v.x) && IsZero(v.y);
}

bool IsZero(vec3 v) {
    return IsZero(v.x) && IsZero(v.y) && IsZero(v.z);
}

bool IsZero(vec4 v) {
    return IsZero(v.x) && IsZero(v.y) && IsZero(v.z) && IsZero(v.w);
}

float MISWeight(float x, float y) {
    return x / (x + y);
}

float GetLuminance(vec3 color) {
    return 0.2126f * color.x + 0.7152f * color.y + 0.0722f * color.z;
}

vec2 EncodeNormal(vec3 n) {
    n /= (abs(n.x) + abs(n.y) + abs(n.z));

    return n.z >= 0.0 ? n.xy : (1 - abs(n.yx)) * (step(vec2(0), n.xy) * 2 - 1);
}

vec3 DecodeNormal(vec2 f) {
    vec3 normal = vec3(f.x, f.y, 1 - abs(f.x) - abs(f.y));
    normal.xy += clamp(normal.z, -1.0f, 0.0f) * (step(vec2(0), normal.xy) * 2 - 1);
    return normalize(normal);
}

// Assume normalized input on +Z hemisphere.
// Output is on [-1, 1].
vec2 EncodeHemiOct(in vec3 v) {
    // Project the hemisphere onto the hemi-octahedron,
    // and then into the xy plane
    vec2 p = v.xy * (1.0 / (abs(v.x) + abs(v.y) + v.z));
    // Rotate and scale the center diamond to the unit square
    return vec2(p.x + p.y, p.x - p.y);
}

vec3 DecodeHemiOct(vec2 e) {
    // Rotate and scale the unit square back to the center diamond
    vec2 temp = vec2(e.x + e.y, e.x - e.y) * 0.5;
    vec3 v    = vec3(temp, 1.0 - abs(temp.x) - abs(temp.y));
    return normalize(v);
}

vec2 ComputeBarycentrics(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3  v0 = b - a, v1 = c - a, v2 = p - a;
    float d00       = dot(v0, v0);
    float d01       = dot(v0, v1);
    float d11       = dot(v1, v1);
    float d20       = dot(v2, v0);
    float d21       = dot(v2, v1);
    float denom_rcp = 1.f / (d00 * d11 - d01 * d01);
    float u         = (d11 * d20 - d01 * d21) * denom_rcp;
    float v         = (d00 * d21 - d01 * d20) * denom_rcp;
    return vec2(u, v);
}

vec3 Reflect(vec3 v) {
    v.x = -v.x;
    v.y = -v.y;
    return v;
}

vec3 Reflect(vec3 v, vec3 normal) {
    return -v + normal * dot(v, normal) * 2.f;
}

vec3 Refract(vec3 v, float cos_theta_t, float eta) {
    float scale = -(cos_theta_t < 0.f ? 1.f / eta : eta);
    return normalize(vec3(scale * v.x, scale * v.y, cos_theta_t));
}

vec3 Refract(vec3 v, vec3 normal, float cos_theta_t, float eta) {
    eta = (cos_theta_t < 0) ? 1.f / eta : eta;
    return normal * (dot(v, normal) * eta + cos_theta_t) - v * eta;
}

// Helper function to reflect the folds of the lower hemisphere
// over the diagonals in the octahedral map
vec2 octWrap(vec2 v) {
    return (1.f - abs(v.yx)) * vec2(v.x >= 0.f ? 1.f : -1.f, v.y >= 0.f ? 1.f : -1.f);
}

/**********************/
// Signed encodings
// Converts a normalized direction to the octahedral map (non-equal area, signed)
// n - normalized direction
// Returns a signed position in octahedral map [-1, 1] for each component
vec2 ndirToOctSigned(vec3 n) {
    // Project the sphere onto the octahedron (|x|+|y|+|z| = 1) and then onto the xy-plane
    vec2 p = n.xy * (1.f / (abs(n.x) + abs(n.y) + abs(n.z)));
    return (n.z < 0.f) ? octWrap(p) : p;
}

// Converts a point in the octahedral map to a normalized direction (non-equal area, signed)
// p - signed position in octahedral map [-1, 1] for each component
// Returns normalized direction
vec3 octToNdirSigned(vec2 p) {
    // https://twitter.com/Stubbesaurus/status/937994790553227264
    vec3  n = vec3(p.x, p.y, 1.0 - abs(p.x) - abs(p.y));
    float t = max(0, -n.z);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}

/**********************/
// Unorm 32 bit encodings
// Converts a normalized direction to the octahedral map (non-equal area, unsigned normalized)
// n - normalized direction
// Returns a packed 32 bit unsigned normalized position in octahedral map
// The two components of the result are stored in UNORM16 format, [0..1]
uint ndirToOctUnorm32(vec3 n) {
    vec2 p = ndirToOctSigned(n);
    p      = clamp(p.xy * 0.5 + 0.5, 0.f, 1.f);
    return uint(p.x * 0xfffe) | (uint(p.y * 0xfffe) << 16);
}

// Converts a point in the octahedral map (non-equal area, unsigned normalized) to normalized direction
// pNorm - a packed 32 bit unsigned normalized position in octahedral map
// Returns normalized direction
vec3 octToNdirUnorm32(uint pUnorm) {
    vec2 p;
    p.x = clamp(float(pUnorm & 0xffff) / 0xfffe, 0.f, 1.f);
    p.y = clamp(float(pUnorm >> 16) / 0xfffe, 0.f, 1.f);
    p   = p * 2.0 - 1.0;
    return octToNdirSigned(p);
}

vec3 ViewDepthToWorldPos(vec2 uv, float view_depth, mat4 clip_to_view, mat4 view_to_world) {
    vec4 clip_pos = vec4(uv * 2.f - 1.f, 0.5f, 1.f);
    vec4 view_pos = clip_to_view * clip_pos;
    view_pos /= view_pos.z;
    view_pos.zw = vec2(1.f);
    view_pos.xyz *= -view_depth;
    return vec3(view_to_world * view_pos);
}

vec3 ACESToneMapping(vec3 color, float adapted_lum) {
    const float A = 2.51f;
    const float B = 0.03f;
    const float C = 2.43f;
    const float D = 0.59f;
    const float E = 0.14f;

    color *= adapted_lum;
    return (color * (A * color + B)) / (color * (C * color + D) + E);
}

vec3 GammaCorrection(vec3 color) {
    float gamma = 1.f / 2.2f;
    return pow(color, vec3(gamma));
}

bool IsValidNeighbor(vec3 s1_normal, vec3 s2_normal, float s1_depth, float s2_depth, float normal_threshold, float depth_threshold) {
    bool valid = true;
    valid      = valid && (dot(s1_normal, s2_normal) >= normal_threshold);
    valid      = valid && (abs(s1_depth - s2_depth) <= depth_threshold);
    return valid;
}

#endif