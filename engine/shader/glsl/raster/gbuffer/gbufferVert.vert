#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "../include/instance.glsl"
#include "../include/camera.glsl"

layout(location = 0) in vec3 in_position;
layout(location = 1) in vec3 in_normal;
layout(location = 2) in vec3 in_tangent;
layout(location = 3) in vec2 in_texcoord;
layout(location = 4) in uint in_instance_index;

layout(location = 0) out vec3 out_position;
layout(location = 1) out vec3 out_normal;
layout(location = 2) out vec3 out_tangent;
layout(location = 3) out vec2 out_texcoord;
layout(location = 4) out vec4 out_ss_pos;
layout(location = 5) out vec4 out_pre_ss_pos;
layout(location = 6) out uint out_instance_index;

// layout(set = 1, binding = 1) readonly buffer InstanceTransformBuffer {
//     InstanceTransform instance_transform[];
// };

// layout(set = 2, binding = 0) uniform GBufferCameraBuffer {
//     GlobalCamera camera;
// };

void main() {
    mat4 model     = instance_transform[in_instance_index].to_world;
    mat4 model_inv = instance_transform[in_instance_index].to_model;

    vec4 pos = model * vec4(in_position, 1.f);

    out_position       = pos.xyz;
    out_normal         = normalize(in_normal * mat3(model_inv));
    out_tangent        = normalize(mat3(model) * in_tangent);
    out_texcoord       = in_texcoord;
    out_ss_pos         = camera.proj * camera.view * pos;
    out_pre_ss_pos     = camera.pre_vp * pos;
    out_instance_index = in_instance_index + 1;

    gl_Position = out_ss_pos;
}