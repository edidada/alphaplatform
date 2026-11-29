#ifndef RASTER_GBUFFER_FUNCTION
#define RASTER_GBUFFER_FUNCTION

#include "common.glsl"
#include "../include/fresnel.glsl"

void FillWithInstanceUniforms(inout GSurface o_surface, MaterialUniform material_info, vec2 tex) {
    
    vec2 repeated_tex = tex ;

    o_surface.emissive = ((material_info.emissive_tex_id >= 0) ?
                             texture(global_srgba8_sampler[nonuniformEXT(material_info.emissive_tex_id)], repeated_tex).xyz :
                             vec3(1.f)) *
                         material_info.emissive.xyz;

    switch (material_info.material_type) {
        case EMatTypeDiffuse: {
            vec3 base_color = ((material_info.attrib0_tex_id >= 0) ?
                                   texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                   vec3(1.f)) *
                               material_info.mat_data0.xyz;
            o_surface.metallic   = 0.f;
            o_surface.base_color = base_color;
            o_surface.roughness  = 1.f;
        } break;
        case EMatTypeConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            vec3 eta = ((material_info.attrib1_tex_id >= 0) ?
                           texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                           vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib2_tex_id >= 0) ?
                         texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).xyz :
                         vec3(1.f)) *
                     material_info.mat_data1.xyz;
            o_surface.metallic   = 1.f;
            o_surface.base_color = FresnelConductorReflectance(eta, k, 1.f) * specular;
            o_surface.roughness  = 0.f;
        } break;
        case EMatTypeRoughConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            float alpha = ((material_info.attrib1_tex_id >= 0) ?
                               texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).x :
                               1.f) *
                          material_info.mat_data1.w;
            vec3 eta = ((material_info.attrib2_tex_id >= 0) ?
                           texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).xyz :
                           vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib3_tex_id >= 0) ?
                         texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib3_tex_id)], repeated_tex).xyz :
                         vec3(1.f)) *
                     material_info.mat_data1.xyz;

            o_surface.metallic   = 1.f;
            o_surface.base_color = FresnelConductorReflectance(eta, k, 1.f) * specular;
            o_surface.roughness  = alpha;
        } break;
        case EMatTypeDielectric: {
            float eta = material_info.mat_data0.w;

            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              material_info.mat_data0.xyz;
            vec3 transmittance = ((material_info.attrib1_tex_id >= 0) ?
                                       texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                                       vec3(1.f)) *
                                   material_info.mat_data1.xyz;

            o_surface.metallic      = 0.f;
            o_surface.base_color    = FresnelDielectricReflectance(eta, 1.f) * specular;
            o_surface.roughness     = 0.f;
            o_surface.transmittance = transmittance;
            o_surface.eta           = eta;
        } break;
        case EMatTypeRoughPlastic: {
            float eta                    = material_info.mat_data0.x;
            float int_fdr                = material_info.mat_data0.y;
            float specular_sampling_weight = material_info.mat_data0.z;
            float alpha                  = material_info.mat_data0.w;

            vec3 diffuse = ((material_info.attrib0_tex_id >= 0) ?
                               texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                               vec3(1.f)) *
                           Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.x));
            vec3 specular = ((material_info.attrib1_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.y));

            alpha *= ((material_info.attrib2_tex_id >= 0) ?
                          texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).x :
                          1.f);

            vec3 base_diffuse  = diffuse * int_fdr * M_PIf;
            vec3 base_specular = specular * specular_sampling_weight * FresnelDielectricReflectance(eta, 1.f) * M_PIf;

            o_surface.metallic   = 0.f;
            o_surface.base_color = base_diffuse * (1.f - base_specular);
            o_surface.roughness  = alpha;
        } break;
        case EMatTypePrinciple: {
            vec3 base_color = ((material_info.attrib0_tex_id >= 0) ?
                                   texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                   vec3(1.f)) *
                               material_info.mat_data0.xyz;
            vec3 orm = ((material_info.attrib1_tex_id >= 0) ?
                            texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                            vec3(0.f, 1.f, 0.f));
            o_surface.metallic   = orm.z;
            o_surface.base_color = base_color;
            o_surface.roughness  = orm.y;
        } break;
    }
}

GSurface GetEmptyMaterial() {
    GSurface surface;
    surface.base_color    = vec3(0.f);
    surface.metallic      = 0.f;
    surface.emissive      = vec3(0.f);
    surface.roughness     = 1.f;
    surface.transmittance = vec3(0.f);
    surface.eta           = 1.f;// air
    return surface;
}

#endif