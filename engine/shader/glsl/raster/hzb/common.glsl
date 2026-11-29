#ifndef RASTER_HZB_COMMON
#define RASTER_HZB_COMMON

#include "../include/common.glsl"
#include "../include/instance.glsl"

const uint BlockSizeX = 16;
const uint BlockSizeY = 16;

struct HZBBuildConstant {
    ivec2 src_mip_size;
    int   dst_mip_level;
};

layout(push_constant) uniform HZBBuildPushConstant {
    HZBBuildConstant hzb;
};

layout(set = 0, binding = 0) uniform sampler2D in_hzb;
layout(set = 0, binding = 1, r32f) uniform image2D out_hzb;

#endif