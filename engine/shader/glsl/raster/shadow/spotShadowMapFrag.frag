#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

layout(location = 0) in vec4 frag_position;

layout(push_constant) uniform ShadowMapPushConstant {
    uint  index;
    vec3  light_position;
    float far_plane;
};

void main() {
    float light_distance = length(frag_position.xyz - light_position);
    light_distance       = light_distance / far_plane;

    gl_FragDepth = light_distance;
}