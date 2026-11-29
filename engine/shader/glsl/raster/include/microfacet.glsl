#ifndef RASTER_MICROFACET
#define RASTER_MICROFACET

#include "common.glsl"
#include "fresnel.glsl"
#include "material.glsl"

// Normal Distribution function --------------------------------------
float D_GGX(float dotNH, float roughness) {
    float alpha  = roughness * roughness;
    float alpha2 = alpha * alpha;
    float denom  = dotNH * dotNH * (alpha2 - 1.0) + 1.0;
    return (alpha2) / (M_PIf * denom * denom);
}

// Geometric Shadowing function --------------------------------------
float G_SchlicksmithGGX(float dotNL, float dotNV, float roughness) {
    float r  = (roughness + 1.0);
    float k  = (r * r) / 8.0;
    float GL = dotNL / (dotNL * (1.0 - k) + k);
    float GV = dotNV / (dotNV * (1.0 - k) + k);
    return GL * GV;
}

// Cook-Torrance: Diffuse & Specular BRDF composition --------------------------------------------
void CookTorranceBRDF(PBRShadingInfo info, vec3 radiance, inout vec3 diffuse, inout vec3 specular) {
    if (info.NdotL > 0.f) {
        float rroughness = max(0.05, info.roughness);
        // D = Normal distribution (Distribution of the microfacets)
        float D = D_GGX(info.NdotH, info.roughness);
        // G = Geometric shadowing term (Microfacets shadowing)
        float G = G_SchlicksmithGGX(info.NdotL, info.NdotV, rroughness);
        // F = Fresnel factor (Reflectance depending on angle of incidence)
        vec3 F = F_Schlick(info.NdotV, info.F0);

        vec3 spec = D * F * G / (4.f * info.NdotL * info.NdotV + Epsilon);

        // kS is equal to Fresnel
        vec3 ks = F;
        // for energy conservation, the diffuse and specular light can't
        // be above 1.0 (unless the surface emits light); to preserve this
        // relationship the diffuse component (kd) should equal 1.0 - ks.
        vec3 kd = vec3(1.f) - ks;
        // multiply kD by the inverse metalness such that only non-metals
        // have diffuse lighting, or a linear blend if partly metal (pure metals
        // have no diffuse light).
        kd *= 1.f - info.metallic;

        diffuse  = kd * info.diffuse * M_1_PIf * info.NdotL * radiance;
        specular = spec * info.NdotL * radiance;
    }
}

#endif