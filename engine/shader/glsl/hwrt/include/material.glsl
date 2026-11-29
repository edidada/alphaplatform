#ifndef BSDF_COMMON
#define BSDF_COMMON

#include "common.glsl"
#include "helperFunction.glsl"
#include "fresnel.glsl"
#include "ggx.glsl"

// bsdf type
const uint EMatTypeDiffuse        = 0;
const uint EMatTypeConductor      = 1;
const uint EMatTypeRoughConductor = 2;
const uint EMatTypeDielectric     = 3;
const uint EMatTypeRoughPlastic   = 4;

// bsdf lobe type
const uint ELobeTypeUnknown             = 0;
const uint ELobeTypeNull                = 1;
const uint ELobeTypeDiffuseReflection   = 1 << 1;
const uint ELobeTypeDiffuseTransmission = 1 << 2;
const uint ELobeTypeGlossyReflection    = 1 << 3;
const uint ELobeTypeGlossyTransmission  = 1 << 4;
const uint ELobeTypeDeltaReflection     = 1 << 5;
const uint ELobeTypeDeltaTransmission   = 1 << 6;
const uint ELobeTypeReflection          = ELobeTypeDiffuseReflection | ELobeTypeGlossyReflection | ELobeTypeDeltaReflection;
const uint ELobeTypeTransmission        = ELobeTypeDiffuseTransmission | ELobeTypeGlossyTransmission | ELobeTypeDeltaTransmission;
const uint ELobeTypeDiffuse             = ELobeTypeDiffuseReflection | ELobeTypeDiffuseTransmission;
const uint ELobeTypeGlossy              = ELobeTypeGlossyReflection | ELobeTypeGlossyTransmission;
const uint ELobeTypeDelta               = ELobeTypeDeltaReflection | ELobeTypeDeltaTransmission;
const uint ELobeTypeAll                 = ELobeTypeReflection | ELobeTypeTransmission | ELobeTypeNull;

bool IsDeltaSurface(Surface surface) {
    return surface.material_type == EMatTypeConductor ||
           surface.material_type == EMatTypeDielectric;
}

vec3 GetSurfaceAlbedo(Surface surface) {
    vec3 albedo = vec3(0.f);
    switch (surface.material_type) {
        case EMatTypeDiffuse: {
            albedo = GetSurfaceDiffuseAlbedo(surface);
        } break;
        case EMatTypeConductor: {
            albedo = GetSurfaceConductorReflectance(surface);
        } break;
        case EMatTypeRoughConductor: {
            albedo = GetSurfaceRoughConductorReflectance(surface);
        } break;
        case EMatTypeDielectric: {
            albedo = GetSurfaceDielectricReflectance(surface);
        } break;
        case EMatTypeRoughPlastic: {
            albedo = GetSurfaceRoughPlasticDiffuseReflectance(surface);
        } break;
    }
    return albedo;
}

float GetSurfaceBsdfPdf(Surface surface, vec3 local_wi, vec3 local_wo) {
    float o_pdf = 0.f;
    switch (surface.material_type) {
        case EMatTypeDiffuse: {
            o_pdf = CosineSampleHemispherePdf(local_wi);
        } break;
        case EMatTypeConductor: {
            o_pdf = 0.f;
        } break;
        case EMatTypeRoughConductor: {
            vec3 wh = normalize(local_wi + local_wo);
            o_pdf   = GGXPdf(local_wo, wh, GetSurfaceRoughConductorAlpha(surface)) *
                    (1.f / dot(local_wo, wh)) * 0.25f;
        } break;
        case EMatTypeDielectric: {
            o_pdf = 0.f;
        } break;
        case EMatTypeRoughPlastic: {
            vec3  wh                       = normalize(local_wi + local_wo);
            float eta                      = GetSurfaceRoughPlasticEta(surface);
            float specular_sampling_weight = GetSurfaceRoughPlasticSpecularSamplingWeight(surface);
            float alpha                    = GetSurfaceRoughPlasticAlpha(surface);
            float fresnel_o                = FresnelDielectricReflectance(eta, local_wo.z);

            float specular_prob = (fresnel_o * specular_sampling_weight) /
                                  (fresnel_o * specular_sampling_weight +
                                   (1.f - fresnel_o) * (1.f - specular_sampling_weight));
            float diffuse_prob = 1.f - specular_prob;

            o_pdf = specular_prob * GGXPdf(local_wo, wh, alpha) / (4.f * dot(local_wi, wh)) +
                    diffuse_prob * CosineSampleHemispherePdf(local_wi);
        } break;
    }
    return o_pdf;
}

void EvalSurfaceBsdf(Surface surface, vec3 local_wi, vec3 local_wo, out vec3 o_diffuse, out vec3 o_specular) {
    switch (surface.material_type) {
        case EMatTypeDiffuse: {
            o_diffuse  = GetSurfaceDiffuseAlbedo(surface) * M_1_PIf;
            o_specular = vec3(0.f);
        } break;
        case EMatTypeConductor: {
            o_diffuse  = vec3(0.f);
            o_specular = vec3(0.f);
        } break;
        case EMatTypeRoughConductor: {
            vec3  eta                  = GetSurfaceRoughConductorEta(surface);
            vec3  k                    = GetSurfaceRoughConductorK(surface);
            float alpha                = GetSurfaceRoughConductorAlpha(surface);
            vec3  specular_reflectance = GetSurfaceRoughConductorReflectance(surface);

            vec3 wh        = normalize(local_wi + local_wo);
            vec3 fresnel_o = FresnelConductorReflectance(eta, k, dot(local_wo, wh));
            o_diffuse      = specular_reflectance * GGXDistributionTerm(wh, alpha) * fresnel_o *
                        GGXGeometryTerm(local_wi, local_wo, alpha) / (4.f * local_wi.z * local_wo.z);

            o_specular = vec3(0.f);
        } break;
        case EMatTypeDielectric: {
            o_diffuse  = vec3(0.f);
            o_specular = vec3(0.f);
        } break;
        case EMatTypeRoughPlastic: {
            vec3  wh                       = normalize(local_wi + local_wo);
            float eta                      = GetSurfaceRoughPlasticEta(surface);
            float int_fdr                  = GetSurfaceRoughPlasticIntFdr(surface);
            float specular_sampling_weight = GetSurfaceRoughPlasticSpecularSamplingWeight(surface);
            vec3  diffuse_reflectance      = GetSurfaceRoughPlasticDiffuseReflectance(surface);
            vec3  specular_reflectance     = GetSurfaceRoughPlasticSpecularReflectance(surface);
            float alpha                    = GetSurfaceRoughPlasticAlpha(surface);

            o_specular = specular_reflectance *
                         FresnelDielectricReflectance(eta, dot(wh, local_wo)) * GGXDistributionTerm(wh, alpha) *
                         GGXGeometryTerm(local_wi, local_wo, alpha) / (4.f * local_wo.z * local_wi.z);

            float fresnel_i = FresnelDielectricReflectance(eta, local_wi.z);
            float fresnel_o = FresnelDielectricReflectance(eta, local_wo.z);
            o_diffuse       = diffuse_reflectance / (1.f - int_fdr) *
                        (1.f - fresnel_i) * (1.f - fresnel_o) * M_1_PIf / (eta * eta);
        } break;
    }
}

uint SampleSurfaceBsdf(Surface surface, vec3 local_wo, inout uint seed, out vec3 o_local_wi, out vec3 o_bsdf, out float o_pdf, bool enable_glass_pass) {
    uint o_lobe_type = ELobeTypeUnknown;
    switch (surface.material_type) {
        case EMatTypeDiffuse: {
            o_local_wi  = CosineSampleHemisphere(rnd(seed), rnd(seed));
            o_bsdf      = GetSurfaceDiffuseAlbedo(surface) * M_1_PIf;
            o_pdf       = CosineSampleHemispherePdf(o_local_wi);
            o_lobe_type = ELobeTypeDiffuseReflection;
        } break;
        case EMatTypeConductor: {
            vec3 specular_reflectance = GetSurfaceConductorReflectance(surface);
            vec3 eta                  = GetSurfaceConductorEta(surface);
            vec3 k                    = GetSurfaceConductorK(surface);

            vec3 fresnel = FresnelConductorReflectance(eta, k, local_wo.z);

            o_local_wi  = Reflect(local_wo);
            o_bsdf      = (o_local_wi.z > 0.0001f) ? specular_reflectance * fresnel / o_local_wi.z :
                                                     vec3(0.f);
            o_pdf       = 1.f;
            o_lobe_type = ELobeTypeDeltaReflection;
        } break;
        case EMatTypeRoughConductor: {
            vec3  eta                  = GetSurfaceRoughConductorEta(surface);
            vec3  k                    = GetSurfaceRoughConductorK(surface);
            float alpha                = GetSurfaceRoughConductorAlpha(surface);
            vec3  specular_reflectance = GetSurfaceRoughConductorReflectance(surface);

            vec3 wh    = GGXSample(local_wo, alpha, vec2(rnd(seed), rnd(seed)));
            o_local_wi = Reflect(local_wo, wh);

            vec3 fresnel_o = FresnelConductorReflectance(eta, k, dot(local_wo, wh));
            o_bsdf         = specular_reflectance * GGXDistributionTerm(wh, alpha) * fresnel_o *
                     GGXGeometryTerm(o_local_wi, local_wo, alpha) / (4.f * o_local_wi.z * local_wo.z);

            o_pdf       = GGXPdf(local_wo, wh, alpha) * (1.f / dot(local_wo, wh)) * 0.25f;
            o_lobe_type = ELobeTypeDiffuseReflection;
        } break;
        case EMatTypeDielectric: {
            float eta                    = GetSurfaceDielectricEta(surface);
            vec3  specular_reflectance   = GetSurfaceDielectricReflectance(surface);
            vec3  specular_transmittance = GetSurfaceDielectricTransmittance(surface);

            float cos_theta_t;
            float fresnel = FresnelDielectricReflectance(eta, local_wo.z, cos_theta_t);
            if ((!enable_glass_pass) || rnd(seed) < fresnel) {
                o_local_wi  = Reflect(local_wo);
                o_bsdf      = specular_reflectance * fresnel / abs(o_local_wi.z);
                o_pdf       = enable_glass_pass ? fresnel : 1.f;
                o_lobe_type = ELobeTypeDeltaReflection;
            } else {
                o_local_wi   = Refract(local_wo, cos_theta_t, eta);
                float factor = cos_theta_t < 0.f ? 1.f / eta : eta;
                o_bsdf       = specular_transmittance * (1.f - fresnel) * factor * factor / abs(o_local_wi.z);
                o_pdf        = 1.f - fresnel;
                o_lobe_type  = ELobeTypeDeltaTransmission;
            }
        } break;
        case EMatTypeRoughPlastic: {
            float eta                      = GetSurfaceRoughPlasticEta(surface);
            float int_fdr                  = GetSurfaceRoughPlasticIntFdr(surface);
            float specular_sampling_weight = GetSurfaceRoughPlasticSpecularSamplingWeight(surface);
            vec3  diffuse_reflectance      = GetSurfaceRoughPlasticDiffuseReflectance(surface);
            vec3  specular_reflectance     = GetSurfaceRoughPlasticSpecularReflectance(surface);
            float alpha                    = GetSurfaceRoughPlasticAlpha(surface);

            float fresnel_o     = FresnelDielectricReflectance(eta, local_wo.z);
            float specular_prob = (fresnel_o * specular_sampling_weight) /
                                  (fresnel_o * specular_sampling_weight +
                                   (1 - fresnel_o) * (1.f - specular_sampling_weight));

            vec2 xi = vec2(rnd(seed), rnd(seed));
            if (xi.y < specular_prob) {
                xi.y /= specular_prob;
                vec3 wh    = GGXSample(local_wo, alpha, xi);
                o_local_wi = Reflect(local_wo, wh);
                o_bsdf     = specular_reflectance *
                         FresnelDielectricReflectance(eta, dot(wh, local_wo)) * GGXDistributionTerm(wh, alpha) *
                         GGXGeometryTerm(o_local_wi, local_wo, alpha) / (4.f * local_wo.z * o_local_wi.z);
                o_pdf       = specular_prob * GGXPdf(local_wo, wh, alpha) / (4.f * dot(o_local_wi, wh));
                o_lobe_type = ELobeTypeGlossyReflection;
            } else {
                xi.y       = (xi.y - specular_prob) / (1.f - specular_prob);
                o_local_wi = CosineSampleHemisphere(xi.x, xi.y);

                float fresnel_i = FresnelDielectricReflectance(eta, o_local_wi.z);
                float fresnel_o = FresnelDielectricReflectance(eta, local_wo.z);
                o_bsdf          = diffuse_reflectance / (1.f - int_fdr) *
                         (1.f - fresnel_i) * (1.f - fresnel_o) * M_1_PIf / (eta * eta);
                o_pdf       = CosineSampleHemispherePdf(o_local_wi) * (1.f - specular_prob);
                o_lobe_type = ELobeTypeDiffuseReflection;
            }
        } break;
    }
    return o_lobe_type;
}

// struct BsdfSampleRecord {
//     vec3  wi;
//     vec3  wo;
//     vec3  f;
//     float pdf;
//     vec2  sampledTex;
//     uint  sampledLobeType;
// };

// void BsdfEvalDiffuse(in HitMaterial material, inout BsdfSampleRecord record) {
//     if (record.wi.z > 0.f && record.wo.z > 0.f) {
//         record.f   = material.albedo * M_1_PIf;
//         record.pdf = CosineSampleHemispherePdf(record.wi);
//     } else {
//         record.f   = vec3(0.f);
//         record.pdf = 0.f;
//     }
// }

// void BsdfSampleDiffuse(in HitMaterial material, inout BsdfSampleRecord record, inout uint seed) {
//     record.wi = CosineSampleHemisphere(rnd(seed), rnd(seed));
//     if (record.wi.z > 0.f && record.wo.z > 0.f) {
//         record.f   = material.albedo * M_1_PIf;
//         record.pdf = CosineSampleHemispherePdf(record.wi);
//     } else {
//         record.f   = vec3(0.f);
//         record.pdf = 0.f;
//     }
//     record.sampledLobeType = ELobeTypeDiffuseReflection;
// }

// void BsdfEval(in HitMaterial material, inout BsdfSampleRecord record) {
//     switch (material.type) {
//         case EMatTypeDiffuse:
//             BsdfEvalDiffuse(material, record);
//             break;
//         case EMatTypeConductor:
//             break;
//         case EMatTypeRoughConductor:
//             break;
//         case EMatTypeDielectric:
//             break;
//         case EMatTypePlastic:
//             break;
//     }
// }

// void BsdfSample(in HitMaterial material, inout BsdfSampleRecord record, inout uint seed) {
//     switch (material.type) {
//         case EMatTypeDiffuse:
//             BsdfSampleDiffuse(material, record, seed);
//             break;
//         case EMatTypeConductor:
//             break;
//         case EMatTypeRoughConductor:
//             break;
//         case EMatTypeDielectric:
//             break;
//         case EMatTypePlastic:
//             break;
//     }
// }

//---------------------------------------------------
// diffuse
//---------------------------------------------------
// void diffuse_getBsdf(inout SampleRecord record) {
//     record.f = record.reflectance / M_PI;
// }

// void diffuse_getPdf(inout SampleRecord record) {
//     record.pdf = dot(record.wi, record.normal) / M_PI;
// }

// void diffuse_sample(inout uint seed, inout SampleRecord record) {
//     vec3 tangent, bitangent;
//     createCoordinateSystem(record.normal, tangent, bitangent);
//     record.wi = samplingHemisphere(seed, tangent, bitangent, record.normal);
//     diffuse_getPdf(record);
//     diffuse_getBsdf(record);
// }

// void diffuse_eval(inout SampleRecord record) {
//     diffuse_getBsdf(record);
//     diffuse_getPdf(record);
// }

// //---------------------------------------------------
// // conductor
// //---------------------------------------------------
// void conductor_getBsdf(inout SampleRecord record) {
//     if (abs(dot(reflect(-record.wo, record.normal), record.wi) - 1) > 0.001)
//         record.f = vec3(0.0);
//     else {
//         vec3 wh = normalize(record.wi + record.wo);
//         // Fresnel reflectance at normal incidence (for metals use albedo color).
//         vec3 F0 = mix(Fdielectric, record.reflectance, record.metallic);
//         // Calculate Fresnel term for direct lighting.
//         vec3 F   = fresnelSchlick(F0, max(0.0, dot(wh, record.wo)));
//         record.f = F / dot(record.wi, record.normal);
//     }
// }

// void conductor_getPdf(inout SampleRecord record) {
//     if (abs(dot(reflect(-record.wo, record.normal), record.wi) - 1) > 0.001)
//         record.pdf = 0.f;
//     else
//         record.pdf = 1.f;
// }

// void conductor_sample(inout uint seed, inout SampleRecord record) {
//     record.wi  = reflect(-record.wo, record.normal);
//     record.pdf = 1.f;

//     vec3 wh = normalize(record.wi + record.wo);
//     // Fresnel reflectance at normal incidence (for metals use albedo color).
//     vec3 F0 = mix(Fdielectric, record.reflectance, record.metallic);
//     // Calculate Fresnel term for direct lighting.
//     vec3 F   = fresnelSchlick(F0, max(0.0, dot(wh, record.wo)));
//     record.f = F / dot(record.wi, record.normal);
// }

// void conductor_eval(inout SampleRecord record) {
//     conductor_getBsdf(record);
//     conductor_getPdf(record);
// }

// //---------------------------------------------------
// // rough conductor
// //---------------------------------------------------
// void roughConductor_getBsdf(inout SampleRecord record) {
//     vec3  wh    = normalize(record.wi + record.wo);
//     float cosWo = dot(record.wo, record.normal);
//     float cosWi = dot(record.wi, record.normal);
//     float cosWh = dot(wh, record.normal);

//     // Fresnel reflectance at normal incidence (for metals use albedo color).
//     vec3 F0 = mix(Fdielectric, record.reflectance, record.metallic);
//     // Calculate Fresnel term for direct lighting.
//     vec3 F = fresnelSchlick(F0, max(0.0, dot(wh, record.wo)));
//     // vec3 fresnel_o = fresnel::ConductorReflectance(eta, k, dot(record.wo, wh));
//     record.f = ndfGGX(cosWh, record.alpha) * F * gaSchlickGGX(cosWi, cosWo, record.alpha) /
//                (4.f * cosWi * cosWo);
// }

// void roughConductor_getPdf(inout SampleRecord record) {
//     vec3  wh    = normalize(record.wi + record.wo);
//     float cosWo = dot(record.wo, record.normal);
//     float cosWi = dot(record.wi, record.normal);
//     float cosWh = dot(wh, record.normal);
//     float cosOH = dot(record.wo, wh);
//     record.pdf  = ggx_pdf(cosWh, cosWo, cosOH, record.alpha) / (4.f * cosOH);
// }

// void roughConductor_sample(inout uint seed, inout SampleRecord record) {
//     record.wi = reflect(-record.wo, ggx_Sample(record, seed));
//     roughConductor_getBsdf(record);
//     roughConductor_getPdf(record);
// }

// void roughConductor_eval(inout SampleRecord record) {
//     roughConductor_getBsdf(record);
//     roughConductor_getPdf(record);
// }

// //---------------------------------------------------
// // Dielectric
// //---------------------------------------------------
// void dielectric_getBsdf(inout SampleRecord record) {
//     record.f = vec3(0.0f);
// }

// void dielectric_getPdf(inout SampleRecord record) {
//     record.pdf = 0.f;
// }

// void dielectric_sample(inout uint seed, inout SampleRecord record) {
//     float cos_theta_t;
//     float fresnel = DielectricReflectance(record.eta, dot(record.wo, record.normal), cos_theta_t);
//     if (rnd(seed) < fresnel) {
//         record.wi  = reflect(-record.wo, record.normal);
//         record.pdf = fresnel;
//         record.f   = record.reflectance * fresnel / dot(record.wi, record.normal);
//     } else {
//         float eta = record.eta;
//         if (cos_theta_t < 0) eta = 1 / eta;
//         record.wi    = record.normal * (dot(record.wo, record.normal) * eta + cos_theta_t) - record.wo * eta;
//         record.pdf   = 1.f - fresnel;
//         float factor = cos_theta_t < 0.f ? 1.f / record.eta : record.eta;
//         record.f     = record.reflectance * (1.f - fresnel) * factor * factor / abs(dot(record.wi, record.normal));
//     }
// }

// void dielectric_eval(inout SampleRecord record) {
//     dielectric_getBsdf(record);
//     dielectric_getPdf(record);
// }

// //---------------------------------------------------
// // Plastic
// //---------------------------------------------------
// void plastic_getBsdf(inout SampleRecord record) {
//     float cos_theta_t;
//     float fresnel_o = DielectricReflectance(record.eta, dot(record.wo, record.normal), cos_theta_t);
//     float fresnel_i = DielectricReflectance(record.eta, dot(record.wi, record.normal), cos_theta_t);
//     float int_fdr   = DiffuseReflectance(1 / record.eta);
//     vec3  diff      = record.reflectance / (1.f - record.reflectance * int_fdr);
//     record.f        = diff * (1.f - fresnel_i) * (1.f - fresnel_o) / (record.eta * record.eta * M_PI);
// }
// void plastic_getPdf(inout SampleRecord record) {
//     float cos_theta_t;
//     float fresnel_o              = DielectricReflectance(record.eta, dot(record.wo, record.normal), cos_theta_t);
//     float dAvg                   = (record.reflectance[0] + record.reflectance[1] + record.reflectance[2]) / 3.0f;
//     float sAvg                   = (record.specularReflectance[0] + record.specularReflectance[1] + record.specularReflectance[2]) / 3.0f;
//     float specular_sample_weight = sAvg / (dAvg + sAvg);
//     float specular_prob          = (fresnel_o * specular_sample_weight) /
//                           (fresnel_o * specular_sample_weight +
//                            (1 - fresnel_o) * (1.f - specular_sample_weight));
//     record.pdf = (1.f - specular_prob) * dot(record.wi, record.normal) / M_PI;
// }
// void plastic_sample(inout uint seed, inout SampleRecord record) {
//     float cos_theta_t;
//     float fresnel_o              = DielectricReflectance(record.eta, dot(record.wo, record.normal), cos_theta_t);
//     float dAvg                   = (record.reflectance[0] + record.reflectance[1] + record.reflectance[2]) / 3.0f;
//     float sAvg                   = (record.specularReflectance[0] + record.specularReflectance[1] + record.specularReflectance[2]) / 3.0f;
//     float specular_sample_weight = sAvg / (dAvg + sAvg);
//     float specular_prob          = (fresnel_o * specular_sample_weight) /
//                           (fresnel_o * specular_sample_weight +
//                            (1 - fresnel_o) * (1.f - specular_sample_weight));
//     float r1 = rnd(seed);
//     float r2 = rnd(seed);
//     if (r1 < specular_prob) {
//         record.wi  = reflect(-record.wo, record.normal);
//         record.pdf = specular_prob;
//         record.f   = record.specularReflectance * fresnel_o / dot(record.wi, record.normal);
//     } else {
//         vec3 x, y, z;
//         createCoordinateSystem(record.normal, x, y);
//         z  = record.normal;
//         r1 = (r1 - specular_prob) / (1 - specular_prob);

//         // samplingHemisphere
//         float sq        = sqrt(r1);
//         vec3  direction = vec3(cos(2 * M_PI * r2) * sq, sin(2 * M_PI * r2) * sq, sqrt(1. - r1));
//         record.wi       = direction.x * x + direction.y * y + direction.z * z;

//         float fresnel_i = DielectricReflectance(record.eta, dot(record.wi, record.normal), cos_theta_t);
//         float int_fdr   = DiffuseReflectance(1 / record.eta);
//         vec3  diff      = record.reflectance / (1.f - record.reflectance * int_fdr);
//         record.f        = diff * (1.f - fresnel_i) * (1.f - fresnel_o) / (record.eta * record.eta * M_PI);
//         record.pdf      = (1.f - specular_prob) * dot(record.wi, record.normal) / M_PI;
//     }
// }

// void plastic_eval(inout SampleRecord record) {
//     plastic_getBsdf(record);
//     plastic_getPdf(record);
// }

// void Sample(inout uint seed, inout SampleRecord record, uint material) {
//     switch (material) {
//         case EMatTypeDiffuse:
//             diffuse_sample(seed, record);
//             break;
//         case EMatTypeConductor:
//             conductor_sample(seed, record);
//             break;
//         case EMatTypeRoughConductor:
//             roughConductor_sample(seed, record);
//             break;
//         case EMatTypeDielectric:
//             dielectric_sample(seed, record);
//             break;
//         case EMatTypePlastic:
//             plastic_sample(seed, record);
//             break;
//     }
// }

// void Eval(inout SampleRecord record, uint material) {
//     switch (material) {
//         case EMatTypeDiffuse:
//             diffuse_eval(record);
//             break;
//         case EMatTypeConductor:
//             conductor_eval(record);
//             break;
//         case EMatTypeRoughConductor:
//             roughConductor_eval(record);
//             break;
//         case EMatTypeDielectric:
//             dielectric_eval(record);
//             break;
//         case EMatTypePlastic:
//             plastic_eval(record);
//             break;
//     }
// }

#endif