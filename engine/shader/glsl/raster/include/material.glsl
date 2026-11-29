#ifndef RASTER_MATERIAL
#define RASTER_MATERIAL

#include "packing.glsl"

// bsdf type
const uint EMatTypeDiffuse        = 0;
const uint EMatTypeConductor      = 1;
const uint EMatTypeRoughConductor = 2;
const uint EMatTypeDielectric     = 3;
const uint EMatTypeRoughPlastic   = 4;
const uint EMatTypePrinciple      = 5;
/**
diffuse:(uint)
    base color : uint
conductor:(float4 * 2)
    eta : float3
    k : float3
    reflectance : float3
dielectric:(float4 * 2)
    eta : float
    reflectance : float3
    transmittance : float3
rough_conductor:(float4 * 2)
    alpha : float
    eta : float3
    k : float3
    reflectance : float3
rough_plastic:(float4 * 2)
    eta : float
    int_fdr : float
    specular_sampling_weight : float
    alpha : float
    nonlinear : bool
    diffuse_reflectance : float3
    specular_reflectance : float3
*/
struct MaterialUniform {
    uint is_two_sided;
    uint material_type;
    int  normal_map_id;
    int  emissive_tex_id;

    int attrib0_tex_id;
    int attrib1_tex_id;
    int attrib2_tex_id;
    int attrib3_tex_id;

    vec4 emissive;
    vec4 mat_data0;
    vec4 mat_data1;

    vec2 texrepeat; // texture repeat factor, used for procedural textures
    uint texuniform; // if true, use texrepeat as uniform, otherwise use it as texture repeat factor
    float alpha;
};

/*
diffuse: data0(base_color)
conductor: data0(eta), data1(k), data2(reflectance)
dielectric: data0(reflectance, eta), data1(transmittance)
rough_conductor: data0(eta), data1(k), data2(reflectance)
rough_plastic: data0(diffuse_reflectance), data1(specular_reflectance), data2(eta,int_fdr,specular_sampling_weight)
*/
struct Surface {
    vec3  world_pos;
    float depth;
    vec3  normal;
    float metallic;
    vec3  base_color;
    float roughness;
    vec3  emissive;
};

// Encapsulate the various inputs used by the various functions in the shading equation
// We store values in this struct to simplify the integration of alternative implementations
// of the shading terms
struct PBRShadingInfo {
    float NdotL;// cos angle between normal and light direction
    float NdotV;// cos angle between normal and view direction
    float NdotH;// cos angle between normal and half vector
    float LdotH;// cos angle between light direction and half vector
    float VdotH;// cos angle between view direction and half vector

    vec3  F0;      // Original reflectance
    float metallic;// Metallic factor
    vec3  diffuse; // already considered by metalness
    float roughness;
};

#endif