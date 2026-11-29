#version 450
#extension GL_KHR_vulkan_glsl : enable

layout(set = 0, binding = 0) uniform sampler2D in_scene_color;
layout(set = 0, binding = 1) uniform sampler2D in_ui_color;
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 out_color;

void main() {
    vec4 scene_color = texture(in_scene_color, uv);
    vec4 ui_color    = texture(in_ui_color, uv);
    out_color        = scene_color + ui_color;
}
