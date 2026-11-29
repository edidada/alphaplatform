#version 460

#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "../include/instance.glsl"

layout(triangles) in;
layout(triangle_strip, max_vertices = 18) out;

layout(set = 0, binding = 1) uniform LightsVPUniformBuffer {
    mat4 light_vp[6];
};

layout(location = 0) out vec4 frag_position;

void main() {
    for (int face = 0; face < 6; ++face) {
        gl_Layer = face;
        for (int i = 0; i < 3; ++i) {
            frag_position = gl_in[i].gl_Position;
            gl_Position   = light_vp[face] * frag_position;
            EmitVertex();
        }
        EndPrimitive();
    }
}