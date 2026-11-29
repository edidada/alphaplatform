#ifndef COMMON_DEFINE
#define COMMON_DEFINE

#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_EXT_shader_explicit_arithmetic_types_int64 : require

#ifndef M_PIf
#define M_PIf 3.14159265358979323846f
#endif
#ifndef M_PI_2f
#define M_PI_2f 1.57079632679489661923f
#endif
#ifndef M_1_PIf
#define M_1_PIf 0.318309886183790671538f
#endif

#define INVALID_LIGHT_INFO_INDEX 0xffffffff

#define DEBUG_MODE_NONE         0
#define DEBUG_MODE_ALBEDO       1
#define DEBUG_MODE_NORMAL       2
#define DEBUG_MODE_POSISTION    3
#define DEBUG_MODE_VIEW_DEPTH   4
#define DEBUG_MODE_WEIGHT_SUM   5
#define DEBUG_MODE_DIFFUSE      6
#define DEBUG_MODE_SPECULAR     7
#define DEBUG_MODE_DEBUG_BUFFER 8

#define GBUFFER_ACCESS_FLAG_READ  (1)
#define GBUFFER_ACCESS_FLAG_WRITE (1 << 1)

#define FLAG_BIT_OFFSET_GAMMA_CORRECTION  (0)
#define FLAG_BIT_OFFSET_ACES_TONE_MAPPING (1)
#define FLAG_BIT_OFFSET_ACCUMULATE        (2)
#define FLAG_BIT_OFFSET_DENOISE           (3)

#define CHECK_FLAG_BIT(flag, offset) (((flag >> offset) & 1) == 1)

const float Epsilon     = 0.00001;
const float MAX_FLOAT   = 1e16;
const vec3  Fdielectric = vec3(0.04);

const float s_valid_neighbor_geometry_normal_threshold = 0.5f;
const float s_valid_neighbor_geometry_depth_threshold  = 0.1f;

const uint  s_light_type_shift             = 24u;
const uint  s_light_type_mask              = 0xffu;
const uint  s_light_radiance_mask          = 0xffffffu;
const uint  s_light_shaping_enable_bit     = 1u << 28;
const uint  s_light_ies_profile_enable_bit = 1u << 29;
const float s_light_min_log2_radiance      = -8.f;
const float s_light_max_log2_radiance      = 40.f;
const float s_backgroud_depth              = 65504.f;

const uint s_presampled_light_sets_num            = 128u;
const uint s_presampled_light_samples_num_per_set = 1024u;

struct Camera {
    mat4 to_world;
    mat4 clip_to_camera;
    mat4 view;// world to camera
    mat4 proj;// camera to clip
};

struct GlobalConstant {
    uint screen_size_x;
    uint screen_size_y;
    uint frame_cnt;
    uint sample_cnt;

    vec3 camera_pos;
    uint light_primitive_cnt;

    Camera camera;
    Camera pre_camera;

    uint  debug_mode;
    float valid_neighbor_geometry_normal_threshold;
    float valid_neighbor_geometry_depth_threshold;
    uint  output_flag;
};

struct GlobalParameters {
    uvec4 second_ray_hit_cnt;
    uvec4 glass_hit_cnt;
};

struct Vertex {
    vec3 pos;
    vec3 normal;
    vec3 tangent;
    vec2 texcoord;
};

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

struct InstanceUniform {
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
};

// struct InstanceUniform {
//     vec3  base_color_factor;
//     float metallic_factor;
//     vec3  specular_factor;
//     float roughness_factor;
//     vec3  emissive_factor;
//     uint  material_type;

//     float eta;
//     uint  is_blend;
//     uint  is_two_sided;
//     uint  has_normal_map;
// };

struct Instance {
    uint64_t vertex_address;
    uint64_t index_address;
    uint64_t material_address;
    uint     face_num;
    int      light_info_start_index;
    mat4     to_world;
    mat4     to_model;
};

struct Light {
    vec3 radiance;
    uint type;
    vec3 dir;
    uint instance_id;// mesh area light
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
    float roughness;
    vec3  normal;
    uint  material_type;
    vec3  emissive;
    float view_depth;

    vec4 mat_data0;
    vec4 mat_data1;
    vec4 mat_data2;

    int light_info_index;
};

vec3 GetSurfaceDiffuseAlbedo(Surface surface) { return surface.mat_data0.xyz; }
void SetSurfaceDiffuseAlbedo(inout Surface surface, vec3 albedo) { surface.mat_data0.xyz = albedo; }

vec3 GetSurfaceConductorEta(Surface surface) { return surface.mat_data0.xyz; }
vec3 GetSurfaceConductorK(Surface surface) { return surface.mat_data1.xyz; }
vec3 GetSurfaceConductorReflectance(Surface surface) { return surface.mat_data2.xyz; }
void SetSurfaceConductorEta(inout Surface surface, vec3 eta) { surface.mat_data0.xyz = eta; }
void SetSurfaceConductorK(inout Surface surface, vec3 k) { surface.mat_data1.xyz = k; }
void SetSurfaceConductorReflectance(inout Surface surface, vec3 reflectance) { surface.mat_data2.xyz = reflectance; }

vec3  GetSurfaceDielectricReflectance(Surface surface) { return surface.mat_data0.xyz; }
float GetSurfaceDielectricEta(Surface surface) { return surface.mat_data0.w; }
vec3  GetSurfaceDielectricTransmittance(Surface surface) { return surface.mat_data1.xyz; }
void  SetSurfaceDielectricReflectance(inout Surface surface, vec3 reflectance) { surface.mat_data0.xyz = reflectance; }
void  SetSurfaceDielectricEta(inout Surface surface, float eta) { surface.mat_data0.w = eta; }
void  SetSurfaceDielectricTransmittance(inout Surface surface, vec3 transmittance) { surface.mat_data1.xyz = transmittance; }

vec3  GetSurfaceRoughConductorEta(Surface surface) { return surface.mat_data0.xyz; }
vec3  GetSurfaceRoughConductorK(Surface surface) { return surface.mat_data1.xyz; }
vec3  GetSurfaceRoughConductorReflectance(Surface surface) { return surface.mat_data2.xyz; }
float GetSurfaceRoughConductorAlpha(Surface surface) { return surface.roughness; }
void  SetSurfaceRoughConductorEta(inout Surface surface, vec3 eta) { surface.mat_data0.xyz = eta; }
void  SetSurfaceRoughConductorK(inout Surface surface, vec3 k) { surface.mat_data1.xyz = k; }
void  SetSurfaceRoughConductorReflectance(inout Surface surface, vec3 reflectance) { surface.mat_data2.xyz = reflectance; }
void  SetSurfaceRoughConductorAlpha(inout Surface surface, float alpha) { surface.roughness = alpha; }

vec3  GetSurfaceRoughPlasticDiffuseReflectance(Surface surface) { return surface.mat_data0.xyz; }
vec3  GetSurfaceRoughPlasticSpecularReflectance(Surface surface) { return surface.mat_data1.xyz; }
float GetSurfaceRoughPlasticEta(Surface surface) { return surface.mat_data2.x; }
float GetSurfaceRoughPlasticIntFdr(Surface surface) { return surface.mat_data2.y; }
float GetSurfaceRoughPlasticSpecularSamplingWeight(Surface surface) { return surface.mat_data2.z; }
float GetSurfaceRoughPlasticAlpha(Surface surface) { return surface.roughness; }
void  SetSurfaceRoughPlasticDiffuseReflectance(inout Surface surface, vec3 diffuse_reflectance) { surface.mat_data0.xyz = diffuse_reflectance; }
void  SetSurfaceRoughPlasticSpecularReflectance(inout Surface surface, vec3 specular_reflectance) { surface.mat_data1.xyz = specular_reflectance; }
void  SetSurfaceRoughPlasticEta(inout Surface surface, float eta) { surface.mat_data2.x = eta; }
void  SetSurfaceRoughPlasticIntFdr(inout Surface surface, float int_fdr) { surface.mat_data2.y = int_fdr; }
void  SetSurfaceRoughPlasticSpecularSamplingWeight(inout Surface surface, float specular_sampling_weight) { surface.mat_data2.z = specular_sampling_weight; }
void  SetSurfaceRoughPlasticAlpha(inout Surface surface, float alpha) { surface.roughness = alpha; }

Surface GetEmptySurface() {
    Surface surface;
    surface.world_pos        = vec3(0.f);
    surface.roughness        = 0.f;
    surface.normal           = vec3(0.f);
    surface.material_type    = 0;
    surface.emissive         = vec3(0.f);
    surface.mat_data0        = vec4(0.f);
    surface.mat_data1        = vec4(0.f);
    surface.mat_data2        = vec4(0.f);
    surface.view_depth       = s_backgroud_depth;
    surface.light_info_index = -1;
    return surface;
}

bool IsSurfaceValid(Surface surface) {
    return surface.view_depth != s_backgroud_depth;
}

struct NextHitSurfaceVBufferData {
    uint instance_id;
    uint primitive_id;
    vec2 bary;

    vec3 throughput;
    uint packed_primary_pixel;
};

struct LightInfo {
    // uint4[0]
    vec3 center;
    uint type_and_normalized_radiance;// RGB8 + uint8

    // uint4[1]
    uint direction1;  // oct-encoded
    uint direction2;  // oct-encoded
    uint scalars;     // 2x float16
    uint log_radiance;// uint16
};

LightInfo GetEmptyLightInfo() {
    LightInfo light_info;
    light_info.center                       = vec3(0);
    light_info.type_and_normalized_radiance = 0;
    light_info.direction1                   = 0;
    light_info.direction2                   = 0;
    light_info.scalars                      = 0;
    light_info.log_radiance                 = 0;
    return light_info;
}

struct TriangleLight {
    vec3  base;
    vec3  edge1;
    vec3  edge2;
    vec3  radiance;
    vec3  normal;
    float area;
};

struct LightSample {
    vec3  world_pos;
    vec3  normal;
    vec3  radiance;
    float solid_angle_pdf;
};

LightSample GetEmptyLightSample() {
    LightSample light_sample;
    light_sample.world_pos       = vec3(0);
    light_sample.normal          = vec3(0);
    light_sample.radiance        = vec3(0);
    light_sample.solid_angle_pdf = 0;
    return light_sample;
}

#endif