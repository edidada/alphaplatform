#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "../include/instance.glsl"

layout(location = 0) in vec3 in_position;
layout(location = 1) in uint in_instance_index;

layout(set = 0, binding = 0) readonly buffer InstanceTransformBuffer {
    InstanceTransform instance_transform[];
};

void main() {
    mat4 model  = instance_transform[in_instance_index].to_world;
    gl_Position = model * vec4(in_position, 1.f);
}