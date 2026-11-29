#include "../include/common.glsl"
#include "../include/material.glsl"
#include "../include/instance.glsl"
#include "../include/camera.glsl"
#include "../include/light.glsl"

struct GSurface {
    vec3  base_color;
    float metallic;
    vec3  emissive;
    float roughness;
    vec3  transmittance;
    float eta;
};

struct CascadedLightVP{
    mat4 light_vp[MAX_CASCADES];
};

layout(push_constant) uniform ODTPushConstant {
    uint  point_light_count;
    uint  dir_light_count;
    uint  spot_light_count;
    uint  debug_mode;
    float light_intensity_scale;
    float min_bias;
    float max_bias;
    uint  max_lod;
    float ibl_scale_ratio;
    float cascadeSplits[MAX_CASCADES];
};

/** Same as Gbuffer*/
/** material resources */
layout(buffer_reference, scalar) readonly buffer MaterialUniforms {
    MaterialUniform mat;
};

layout(set = 0, binding = 0) uniform sampler2D[] global_srgba8_sampler;
layout(set = 0, binding = 1) uniform sampler2D[] global_rgba8_sampler;
layout(set = 0, binding = 2) uniform sampler2D[] global_rgba32_sampler;

layout(set = 1, binding = 0, scalar) readonly buffer InstanceUniformBuffer {
    InstanceUniform instance_uniform[];
};

layout(set = 1, binding = 1) readonly buffer InstanceTransformBuffer {
    InstanceTransform instance_transform[];
};

// layout(set = 2, binding = 0) uniform GBufferCameraBuffer {
//     GlobalCamera camera;
// };

/** Same as DI*/
layout(set = 2, binding = 0) readonly buffer LightsUniformBuffer { RasterPointLight light_data[]; };
layout(set = 2, binding = 1) uniform         DICameraBuffer { GlobalCamera camera; }; // 唯一的相机定义
layout(set = 2, binding = 2) readonly buffer DirLightsUniformBuffer { RasterDirLight dir_light_data[]; };
layout(set = 2, binding = 3) readonly buffer LightsVPUniformBuffer { CascadedLightVP lightSpaceMatrices[]; };
layout(set = 2, binding = 4) readonly buffer SpotLightsUniformBuffer { RasterSpotLight spot_light_data[]; };
layout(set = 2, binding = 5) readonly buffer SpotLightsVPUniformBuffer { mat4 spotLightSpaceMatrices[]; };

layout(set = 3, binding = 0) uniform samplerCube skybox;
layout(set = 3, binding = 1) uniform samplerCube irradiance_map;
layout(set = 3, binding = 2) uniform samplerCube prefiltered_cubemap;
layout(set = 3, binding = 3) uniform sampler2D brdf_lut;

layout(set = 4, binding = 0) uniform samplerCube[] shadowmap;
layout(set = 5, binding = 0) uniform sampler2DArray cascade_shadowmap;
layout(set = 6, binding = 0) uniform sampler2DArray spot_shadowmap;

const uint pcf_samples = 20;

const vec3 SampleOffsetDirections[20] = vec3[](
    vec3(1, 1, 1), vec3(1, -1, 1), vec3(-1, -1, 1), vec3(-1, 1, 1),
    vec3(1, 1, -1), vec3(1, -1, -1), vec3(-1, -1, -1), vec3(-1, 1, -1),
    vec3(1, 1, 0), vec3(1, -1, 0), vec3(-1, -1, 0), vec3(-1, 1, 0),
    vec3(1, 0, 1), vec3(-1, 0, 1), vec3(1, 0, -1), vec3(-1, 0, -1),
    vec3(0, 1, 1), vec3(0, -1, 1), vec3(0, -1, -1), vec3(0, 1, -1));

// glsl trick to generate a random number
float random(vec2 co){
    return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453);
}

const int POISSON_SAMPLES = 16;
const vec2 POISSON_DISK[16] = vec2[](
   vec2( -0.94201624, -0.39906216 ), vec2( 0.94558609, -0.76890725 ),
   vec2( -0.094184101, -0.92938870 ), vec2( 0.34495938, 0.29387760 ),
   vec2( -0.91588581, 0.45771432 ), vec2( -0.81544232, -0.87912464 ),
   vec2( -0.38277543, 0.27676845 ), vec2( 0.97484398, 0.75648379 ),
   vec2( 0.44323325, -0.97511554 ), vec2( 0.53742981, -0.47373420 ),
   vec2( -0.26496911, -0.41893023 ), vec2( 0.79197514, 0.19090188 ),
   vec2( -0.24188840, 0.99706507 ), vec2( -0.81409955, 0.91437590 ),
   vec2( 0.19984126, 0.78641367 ), vec2( 0.14383161, -0.14100790 )
);