#version 460

#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "../include/common.glsl"
#include "common.glsl"
#include "../include/instance.glsl"

layout(triangles) in;
layout(triangle_strip, max_vertices = 3*MAX_CASCADES*2) out; // 输出的顶点数 = 3个顶点 * MAX_CASCADES

layout(set = 0, binding = 1) uniform LightsVPUniformBuffer {
    mat4 light_vp[MAX_CASCADES*2];
};

layout(push_constant) uniform CascadeShadowMapPushConstant {
    uint index;
};

void main() {
    for (int cascade = 0; cascade < MAX_CASCADES; ++cascade) {
        gl_Layer = int(index * MAX_CASCADES * 2) + cascade * 2;
        for (int i = 0; i < 3; ++i) {
            gl_Position = light_vp[cascade*2] * gl_in[i].gl_Position;
            EmitVertex();
        }
        EndPrimitive();
        // Adjoint
        gl_Layer = int(index * MAX_CASCADES * 2) + cascade * 2 + 1;
        for (int i = 0; i < 3; ++i) {
            gl_Position = light_vp[cascade*2 + 1] * gl_in[i].gl_Position;
            EmitVertex();
        }
        EndPrimitive();
    }
}
