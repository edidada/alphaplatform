#version 460
#extension GL_KHR_vulkan_glsl : enable

layout(location = 0) out vec2 out_uv;

void main() {
    out_uv      = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
    gl_Position = vec4(out_uv * 2.f - 1.f, 0.f, 1.f);
    out_uv.y    = 1.f - out_uv.y;
}