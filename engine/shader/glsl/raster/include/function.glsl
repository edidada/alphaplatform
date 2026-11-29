#ifndef RASTER_FUNCTION
#define RASTER_FUNCTION

vec3 WorldPosFromDepth(float depth, vec2 in_uv, mat4 inv_vp) {
    vec4 clip_pos = vec4(in_uv * 2.f - 1.f, depth, 1.f);
    vec4 world_w  = inv_vp * clip_pos;
    return world_w.xyz / world_w.w;
}

#endif