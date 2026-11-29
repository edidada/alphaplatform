#ifndef RASTER_SSGI_COMMON
#define RASTER_SSGI_COMMON

#include "../include/common.glsl"
#include "../include/instance.glsl"
#include "../include/camera.glsl"
#include "../include/material.glsl"

const uint BlockSizeX = 16;
const uint BlockSizeY = 16;

struct SSGIRay {
    vec3  origin;
    vec3  dir;
    float tmax;
};

struct SSGIConstant {
    ivec2 screen_size;
    uint  debug_type;
    int   max_mip_level;
};

layout(push_constant) uniform PushConstant {
    SSGIConstant ssgi;
};

layout(set = 0, binding = 0) uniform SSGICameraBuffer {
    GlobalCamera camera;
};
layout(set = 0, binding = 1) uniform sampler2D hzb;

layout(set = 1, binding = 0) uniform sampler2D base_color_metallic_attach;
layout(set = 1, binding = 1) uniform sampler2D normal_depth_attach;
layout(set = 1, binding = 2) uniform sampler2D emissive_roughness_attach;
layout(set = 1, binding = 3) uniform sampler2D motion_attach;

#endif