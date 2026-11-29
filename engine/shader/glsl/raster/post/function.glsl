#ifndef RASTER_POST_TONEMAP
#define RASTER_POST_TONEMAP

const float exposure = 2.f;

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

vec3 SRGBtoLINEAR(vec3 srgbIn) {
    vec3 bLess  = step(vec3(0.04045), srgbIn);
    vec3 linOut = mix(srgbIn / vec3(12.92), pow((srgbIn + vec3(0.055)) / vec3(1.055), vec3(2.4)), bLess);
    return linOut;
}

#endif