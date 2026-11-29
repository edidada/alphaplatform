#version 460

#extension GL_KHR_vulkan_glsl : enable
#extension GL_GOOGLE_include_directive : enable

#include "../include/camera.glsl"

layout(location = 0) in vec3 in_pos;
layout(location = 0) out vec3 out_pos;

layout(set = 0, binding = 0) uniform SkyboxCameraBuffer {
    GlobalCamera camera;
};

void main() {
    out_pos = -in_pos;

    mat4 rot_view = mat4(mat3(camera.view));// remove translation from the view matrix
    vec4 clip_pos = camera.proj * rot_view * vec4(in_pos, 1.f);

    gl_Position = clip_pos.xyww;
}