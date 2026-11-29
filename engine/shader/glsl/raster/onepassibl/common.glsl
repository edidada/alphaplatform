#ifndef RASTER_ONEPASS_IBL_COMMON
#define RASTER_ONEPASS_IBL_COMMON

#extension GL_EXT_shader_explicit_arithmetic_types_int64 : require

#include "../include/common.glsl"
#include "../include/material.glsl"
#include "../include/light.glsl"
#include "../include/instance.glsl"
#include "../include/camera.glsl"

layout(push_constant) uniform IBLPushConstant {
    uint max_lod;
    uint light_count;
    uint debug_mode;
};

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

layout(set = 1, binding = 2) uniform IBLCameraBuffer {
    GlobalCamera camera;
};

struct GSurface {
    vec3  base_color;
    float metallic;
    vec3  emissive;
    float roughness;
};

#endif