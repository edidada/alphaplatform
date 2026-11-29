#ifndef RASTER_IBL_COMMON
#define RASTER_IBL_COMMON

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

layout(set = 0, binding = 0) readonly buffer LightsUniformBuffer {
    RasterPointLight light_data[];
};
layout(set = 0, binding = 1) uniform IBLCameraBuffer {
    GlobalCamera camera;
};

layout(set = 1, binding = 0) uniform sampler2D base_color_metallic_attach;
layout(set = 1, binding = 1) uniform sampler2D normal_depth_attach;
layout(set = 1, binding = 2) uniform sampler2D emissive_roughness_attach;
layout(set = 1, binding = 3) uniform sampler2D motion_attach;

#endif