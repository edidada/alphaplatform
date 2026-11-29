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
layout(triangle_strip, max_vertices = 3) out; // 输出的顶点数 = 3个顶点 * MAX_CASCADES

layout(set = 0, binding = 1) readonly buffer LightsVPUniformBuffer {
    mat4 lightSpaceMatrices[];
};

layout(push_constant) uniform ShadowMapPushConstant {
    uint  index;
    vec3  light_position;
    float far_plane;
};

layout(location = 0) out vec4 frag_position;

void main() {
    gl_Layer = int(index);
    for (int i = 0; i < 3; ++i) {
        frag_position = gl_in[i].gl_Position;
        gl_Position = lightSpaceMatrices[int(index)] * gl_in[i].gl_Position;
        EmitVertex();
    }
    EndPrimitive();
}