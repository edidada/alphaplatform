#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_ray_tracing : require
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"

layout(location = 0) rayPayloadInEXT Payload prd;
hitAttributeEXT vec2 attribs;

void main() {
    uint instance_id  = gl_InstanceCustomIndexEXT;
    uint primitive_id = gl_PrimitiveID;
    vec3 bary         = vec3(1.0 - attribs.x - attribs.y, attribs.x, attribs.y);
    vec3 ray_o        = gl_WorldRayOriginEXT;

    prd.hit_surface  = GetSurface(instance_id, primitive_id, bary, ray_o, true);
    prd.instance_id  = instance_id;
    prd.primitive_id = primitive_id;
    prd.bary         = bary.yz;
    prd.miss         = false;
}