#ifndef GBUFFER_COMMON
#define GBUFFER_COMMON

#include "../include/common.glsl"

#define INSTANCE_ACCESS_ENABLE
#define HWRT_ENABLE
#define GBUFFER_ACCESS_FLAGS GBUFFER_ACCESS_FLAG_WRITE
#include "../include/global.glsl"

struct GbufferPayload {
    Surface hit_surface;
    vec2    bary;
    uint    instance_id;
    uint    primitive_id;
    uint    miss;
};
#endif