#version 460

#extension GL_KHR_vulkan_glsl : enable

layout(location = 0) in vec3 in_pos;

layout(location = 0) out vec4 out_skybox;

layout(set = 0, binding = 1) uniform samplerCube u_cubemap;

void main(void) {
    vec3 env_color = texture(u_cubemap, in_pos).rgb;

    out_skybox = vec4(env_color, 1.f);
}