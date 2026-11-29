#ifndef RASTER_POSTPROCESS_COMMON
#define RASTER_POSTPROCESS_COMMON

#include "../include/common.glsl"

const uint BlockSizeX = 16;
const uint BlockSizeY = 16;

struct PostProcessConstant {
    ivec2 resolution;
    uint  gamma_correction;
    uint  tone_mapping;
    uint  debug_mode;
    uint  show_di;
    uint  show_gi;
    float near_plane;
    float far_plane;
    float depth_vis_min;
    float depth_vis_max;
    float depth_vis_gamma;
    uint  depth_vis_log_scale;
};

layout(push_constant) uniform PostProcessPushConstant {
    PostProcessConstant post;
};

// layout(set = 0, binding = 0) uniform sampler2D in_di;
// layout(set = 0, binding = 1) uniform sampler2D in_gi;
// layout(set = 0, binding = 2, rgba32f) uniform image2D out_result;

layout(set = 1, binding = 0) uniform sampler2D base_color_metallic_attach;
layout(set = 1, binding = 1) uniform sampler2D normal_depth_attach;
layout(set = 1, binding = 2) uniform sampler2D emissive_roughness_attach;
layout(set = 1, binding = 3) uniform sampler2D motion_attach;

#endif
