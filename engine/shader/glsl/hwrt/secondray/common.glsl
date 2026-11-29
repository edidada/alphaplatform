#ifndef SECOND_RAY_BRDF_COMMON
#define SECOND_RAY_BRDF_COMMON

#extension GL_GOOGLE_include_directive : enable

#define INSTANCE_ACCESS_ENABLE
#define HWRT_ENABLE
#define GBUFFER_ACCESS_FLAGS GBUFFER_ACCESS_FLAG_READ
#include "../include/global.glsl"
#include "../include/light.glsl"

struct Payload {
    Surface hit_surface;
    uint    instance_id;
    uint    primitive_id;
    vec2    bary;
    bool    miss;
};

#endif