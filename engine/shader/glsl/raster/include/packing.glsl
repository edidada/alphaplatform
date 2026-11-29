#ifndef RASTER_PACKING
#define RASTER_PACKING

uint Pack_R8_UFLOAT(float r) {
    const float d    = 0.5f;
    const uint  mask = (1U << 8) - 1U;

    return uint(uint(floor(r * mask + d)) & mask);
}

float Unpack_R8_UFLOAT(uint r) {
    const uint mask = (1U << 8) - 1U;

    return float(r & mask) / float(mask);
}

uint Pack_R10_UFLOAT(float r) {
    const float d    = 0.5f;
    const uint  mask = (1U << 10) - 1U;

    return uint(uint(floor(r * mask + d)) & mask);
}

float Unpack_R10_UFLOAT(uint r) {
    const uint mask = (1U << 10) - 1U;

    return float(r & mask) / float(mask);
}

uint Pack_R11_UFLOAT(float r) {
    const float d    = 0.5f;
    const uint  mask = (1U << 11) - 1U;

    return uint(uint(floor(r * mask + d)) & mask);
}

float Unpack_R11_UFLOAT(uint r) {
    const uint mask = (1U << 11) - 1U;

    return float(r & mask) / float(mask);
}

uint Pack_R16_UFLOAT(float r) {
    const float d    = 0.5f;
    const uint  mask = (1U << 16) - 1U;

    return uint(uint(floor(r * mask + d)) & mask);
}

float Unpack_R16_UFLOAT(uint r) {
    const uint mask = (1U << 16) - 1U;

    return float(r & mask) / float(mask);
}

uint Pack_R8G8B8_UFLOAT(vec3 rgb) {
    uint r = Pack_R8_UFLOAT(rgb.r);
    uint g = Pack_R8_UFLOAT(rgb.g) << 8;
    uint b = Pack_R8_UFLOAT(rgb.b) << 16;
    return r | g | b;
}

vec3 Unpack_R8G8B8_UFLOAT(uint rgb) {
    float r = Unpack_R8_UFLOAT(rgb);
    float g = Unpack_R8_UFLOAT(rgb >> 8);
    float b = Unpack_R8_UFLOAT(rgb >> 16);
    return vec3(r, g, b);
}

uint Pack_R8G8B8A8_Gamma_UFLOAT(vec4 rgba) {
    const float gamma = 2.2;

    rgba   = pow(clamp(rgba, 0, 1), vec4(1.0 / gamma));
    uint r = Pack_R8_UFLOAT(rgba.r);
    uint g = Pack_R8_UFLOAT(rgba.g) << 8;
    uint b = Pack_R8_UFLOAT(rgba.b) << 16;
    uint a = Pack_R8_UFLOAT(rgba.a) << 24;
    return r | g | b | a;
}

vec4 Unpack_R8G8B8A8_Gamma_UFLOAT(uint rgba) {
    const float gamma = 2.2;

    float r = Unpack_R8_UFLOAT(rgba);
    float g = Unpack_R8_UFLOAT(rgba >> 8);
    float b = Unpack_R8_UFLOAT(rgba >> 16);
    float a = Unpack_R8_UFLOAT(rgba >> 24);
    vec4  v = vec4(r, g, b, a);
    v       = pow(clamp(v, 0, 1), vec4(gamma));
    return v;
}

uint Pack_R11G11B10_UFLOAT(vec3 rgb) {
    uint r = Pack_R11_UFLOAT(rgb.r);
    uint g = Pack_R11_UFLOAT(rgb.g) << 11;
    uint b = Pack_R10_UFLOAT(rgb.b) << 22;
    return r | g | b;
}

vec3 Unpack_R11G11B10_UFLOAT(uint rgb) {
    float r = Unpack_R11_UFLOAT(rgb);
    float g = Unpack_R11_UFLOAT(rgb >> 11);
    float b = Unpack_R10_UFLOAT(rgb >> 22);
    return vec3(r, g, b);
}

uint Pack_R8G8B8A8_UFLOAT(vec4 rgba) {
    uint r = Pack_R8_UFLOAT(rgba.r);
    uint g = Pack_R8_UFLOAT(rgba.g) << 8;
    uint b = Pack_R8_UFLOAT(rgba.b) << 16;
    uint a = Pack_R8_UFLOAT(rgba.a) << 24;
    return r | g | b | a;
}

vec4 Unpack_R8G8B8A8_UFLOAT(uint rgba) {
    float r = Unpack_R8_UFLOAT(rgba);
    float g = Unpack_R8_UFLOAT(rgba >> 8);
    float b = Unpack_R8_UFLOAT(rgba >> 16);
    float a = Unpack_R8_UFLOAT(rgba >> 24);
    return vec4(r, g, b, a);
}

uint Pack_R16G16_UFLOAT(vec2 rg) {
    uint r = Pack_R16_UFLOAT(rg.r);
    uint g = Pack_R16_UFLOAT(rg.g) << 16;
    return r | g;
}

vec2 Unpack_R16G16_UFLOAT(uint rg) {
    float r = Unpack_R16_UFLOAT(rg);
    float g = Unpack_R16_UFLOAT(rg >> 16);
    return vec2(r, g);
}

// Todo: FLOAT is not consistent with the rest of the naming here, they should be changed
// to UNORM as they do not actually decode into full floats but are rather normalized unsigned
// floats, whereas this should be a SFLOAT.
uint Pack_R16G16_FLOAT(vec2 rg) {
    return packHalf2x16(rg.xy);
}

uvec2 Pack_R16G16B16A16_FLOAT(vec4 rgba) {
    return uvec2(Pack_R16G16_FLOAT(rgba.rg), Pack_R16G16_FLOAT(rgba.ba));
}

vec2 Unpack_R16G16_FLOAT(uint rg) {
    return unpackHalf2x16(rg);
}

vec4 Unpack_R16G16B16A16_FLOAT(uvec2 rgba) {
    return vec4(Unpack_R16G16_FLOAT(rgba.x), Unpack_R16G16_FLOAT(rgba.y));
}

uint Pack_R8_SNORM(float value) {
    return int(clamp(value, -1.0, 1.0) * 127.0) & 0xff;
}

float Unpack_R8_SNORM(uint value) {
    int signedValue = int(value << 24) >> 24;
    return clamp(float(signedValue) / 127.0, -1.0, 1.0);
}

uint Pack_RGB8_SNORM(vec3 rgb) {
    uint r = Pack_R8_SNORM(rgb.r);
    uint g = Pack_R8_SNORM(rgb.g) << 8;
    uint b = Pack_R8_SNORM(rgb.b) << 16;
    return r | g | b;
}

vec3 Unpack_RGB8_SNORM(uint value) {
    return vec3(
        Unpack_R8_SNORM(value),
        Unpack_R8_SNORM(value >> 8),
        Unpack_R8_SNORM(value >> 16));
}

uint Pack_RGBA8_SNORM(vec4 rgb) {
    uint r = Pack_R8_SNORM(rgb.r);
    uint g = Pack_R8_SNORM(rgb.g) << 8;
    uint b = Pack_R8_SNORM(rgb.b) << 16;
    uint a = Pack_R8_SNORM(rgb.a) << 24;
    return r | g | b | a;
}

vec4 Unpack_RGBA8_SNORM(uint value) {
    return vec4(
        Unpack_R8_SNORM(value),
        Unpack_R8_SNORM(value >> 8),
        Unpack_R8_SNORM(value >> 16),
        Unpack_R8_SNORM(value >> 24));
}
#endif