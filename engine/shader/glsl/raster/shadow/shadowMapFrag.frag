#version 460
#extension GL_KHR_vulkan_glsl : enable

layout(location = 0) in vec4 frag_position;

layout(push_constant) uniform ShadowMapPushConstant {
    vec3  light_position;
    float far_plane;
};

void main() {
    float light_distance = length(frag_position.xyz - light_position);
    light_distance       = light_distance / far_plane;

    gl_FragDepth = light_distance;
}