#ifndef GGX_GLSL
#define GGX_GLSL

#include "common.glsl"
#include "helperFunction.glsl"

#define GGX_Sample_Visible_Area

float GGXLambda(vec3 w, float alpha) {
    float a2 = alpha * alpha;
    vec3  v2 = w * w;
    return (-1.f + sqrt(1.f + (v2.x + v2.y) * a2 / v2.z)) / 2.f;
}

float GGXG1Term(vec3 w, float alpha) {
    return 1.f / (1.f + GGXLambda(w, alpha));
}

float GGXGeometryTerm(vec3 wi, vec3 wo, float alpha) {
    return GGXG1Term(wi, alpha) * GGXG1Term(wo, alpha);
}

float GGXDistributionTerm(vec3 wh, float alpha) {
    float a2 = alpha * alpha;
    vec3  v2 = wh * wh;
    float t  = (v2.x + v2.y) / a2 + v2.z;
    return 1.f / (M_PIf * a2 * t * t);
}

float GGXPdf(vec3 wo, vec3 wh, float alpha) {
#ifdef GGX_Sample_Visible_Area
    return GGXDistributionTerm(wh, alpha) * GGXG1Term(wo, alpha) * dot(wo, wh) / abs(wo.z);
#else
    return GGXDistributionTerm(wh, alpha) * abs(wh.z);
#endif
}

vec3 GGXSample(vec3 wo, float alpha, vec2 xi) {
#ifdef GGX_Sample_Visible_Area
    // sample GGX VNDF
    vec3 vh = normalize(vec3(alpha * wo.x, alpha * wo.y, wo.z));

    vec3 T1 = wo.z < 0.9999f ? normalize(cross(vec3(0.f, 0.f, 1.f), vh)) : vec3(1.f, 0.f, 0.f);
    vec3 T2 = cross(vh, T1);

    float r   = sqrt(xi.x);
    float phi = 2.f * M_PIf * xi.y;
    float t1  = r * cos(phi);
    float t2  = r * sin(phi);
    float s   = 0.5f * (1.f + vh.z);
    t2        = (1.f - s) * sqrt(1.f - t1 * t1) + s * t2;

    vec3 nh = t1 * T1 + t2 * T2 + sqrt(max(0.f, 1.f - t1 * t1 - t2 * t2)) * vh;
    vec3 ne = vec3(alpha * nh.x, alpha * nh.y, max(0.f, nh.z));
    return normalize(ne);
#else
    float phi        = 2.f * M_PIf * xi.y;
    float tan_theta2 = alpha * alpha * xi.x / (1.f - xi.x);
    float cos_theta  = 1.f / sqrt(1.f + tan_theta2);
    float sin_theta  = sqrt(1.f - cos_theta * cos_theta);
    return vec3(sin_theta * cos(phi), sin_theta * sin(phi), cos_theta);
#endif
}

float GGXLambda(vec3 w, vec2 alpha) {
    float ax2 = alpha.x * alpha.x;
    float ay2 = alpha.y * alpha.y;
    vec3  v2  = w * w;
    return (-1.f + sqrt(1.f + (v2.x * ax2 + v2.y * ay2) / v2.z)) / 2.f;
}

float GGXG1Term(vec3 w, vec2 alpha) {
    return 1.f / (1.f + GGXLambda(w, alpha));
}

float GGXGeometryTerm(vec3 wi, vec3 wo, vec2 alpha) {
    return GGXG1Term(wi, alpha) * GGXG1Term(wo, alpha);
}

float GGXDistributionTerm(vec3 wh, vec2 alpha) {
    float ax2 = alpha.x * alpha.x;
    float ay2 = alpha.y * alpha.y;
    vec3  v2  = wh * wh;
    return 1.f / (M_PIf * alpha.x * alpha.y * (v2.x / ax2 + v2.y / ay2 + v2.z) * (v2.x / ax2 + v2.y / ay2 + v2.z));
}

float GGXPdf(vec3 wo, vec3 wh, vec2 alpha) {
#ifdef GGX_Sample_Visible_Area
    return GGXDistributionTerm(wh, alpha) * GGXG1Term(wo, alpha) * dot(wo, wh) / abs(wo.z);
#else
    return GGXDistributionTerm(wh, alpha) * abs(wh.z);
#endif
}

vec3 GGXSample(vec3 wo, vec2 alpha, vec2 xi) {
#ifdef GGX_Sample_Visible_Area
    // sample GGX VNDF
    vec3 vh = normalize(vec3(alpha.x * wo.x, alpha.y * wo.y, wo.z));

    vec3 T1 = wo.z < 0.9999f ? normalize(cross(vec3(0.f, 0.f, 1.f), vh)) : vec3(1.f, 0.f, 0.f);
    vec3 T2 = cross(vh, T1);

    float r   = sqrt(xi.x);
    float phi = 2.f * M_PIf * xi.y;
    float t1  = r * cos(phi);
    float t2  = r * sin(phi);
    float s   = 0.5f * (1.f + vh.z);
    t2        = (1.f - s) * sqrt(1.f - t1 * t1) + s * t2;

    vec3 nh = t1 * T1 + t2 * T2 + sqrt(max(0.f, 1.f - t1 * t1 - t2 * t2)) * vh;
    vec3 ne = vec3(alpha.x * nh.x, alpha.y * nh.y, max(0.f, nh.z));
    return normalize(ne);
#else
    float phi = atan(alpha.y / alpha.x * tan(2 * M_PIf * xi.y + 0.5f * M_PIf));
    if (xi.y > 0.5f) phi += M_PIf;
    float sin_phi    = sin(phi);
    float cos_phi    = cos(phi);
    float x2         = alpha.x * alpha.x;
    float y2         = alpha.y * alpha.y;
    float a2         = 1.f / (cos_phi * cos_phi / x2 + sin_phi * sin_phi / y2);
    float tan_theta2 = a2 * xi.x / (1.f - xi.x);
    float cos_theta  = 1.f / sqrt(1.f + tan_theta2);
    float sin_theta  = sqrt(1.f - cos_theta * cos_theta);
    return vec3(sin_theta * cos_phi, sin_theta * sin_phi, cos_theta);
#endif
}

#endif