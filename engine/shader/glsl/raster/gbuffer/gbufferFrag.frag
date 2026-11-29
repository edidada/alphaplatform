#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "function.glsl"

// layout(push_constant) uniform GBufferPushConstant {
//     uint dummy;
// };

// /** material resources */
// layout(buffer_reference, scalar) readonly buffer MaterialUniforms {
//     MaterialUniform mat;
// };

// layout(set = 0, binding = 0) uniform sampler2D[] global_srgba8_sampler;
// layout(set = 0, binding = 1) uniform sampler2D[] global_rgba8_sampler;
// layout(set = 0, binding = 2) uniform sampler2D[] global_rgba32_sampler;

// layout(set = 1, binding = 0, scalar) readonly buffer InstanceUniformBuffer {
//     InstanceUniform instance_uniform[];
// };

// layout(set = 2, binding = 0) uniform GBufferCameraBuffer {
//     GlobalCamera camera;
// };

layout(location = 0) in vec3 in_pos;
layout(location = 1) in vec3 in_normal;
layout(location = 2) in vec3 in_tangent;
layout(location = 3) in vec2 in_texcoord;
layout(location = 4) in vec4 in_ss_pos;
layout(location = 5) in vec4 in_pre_ss_pos;
layout(location = 6) flat in uint in_instance_index;

layout(location = 0) out vec4 out_gbuffer_basecolor_metallic;
layout(location = 1) out vec4 out_gbuffer_normal_depth;
layout(location = 2) out vec4 out_gbuffer_emmisive_roughness;
layout(location = 3) out vec4 out_gbuffer_motion;

void main() {
    int ins_id = int(in_instance_index) - 1;

    if (ins_id < 0)
        discard;

    MaterialUniform mat_info = MaterialUniforms(instance_uniform[ins_id].material_address).mat;
     // Deal with texuniform 
    vec2 base_uv;
    vec2 repeat_factor = mat_info.texrepeat;
    // repeat_factor = vec2(1.f / repeat_factor.x, 1.f / repeat_factor.y);
    if (mat_info.texuniform == 1) {
        vec3 blend_weights = abs(in_normal);
        
        float blend_sharpness = 3.0;
        blend_weights = pow(blend_weights, vec3(blend_sharpness));
        
        blend_weights = blend_weights / (blend_weights.x + blend_weights.y + blend_weights.z);

        vec2 uv_x = vec2(in_pos.z, in_pos.y);
        vec2 uv_y = in_pos.xz;
        vec2 uv_z = vec2(in_pos.x, in_pos.y);
        
        base_uv = uv_x * blend_weights.x +
                  uv_y * blend_weights.y +
                  uv_z * blend_weights.z;
        repeat_factor = repeat_factor / 2.0f;
    } else {
        base_uv = in_texcoord;
    }
    vec2 final_uv = base_uv * repeat_factor;

    vec3 normal   = in_normal;
    vec3 view_dir = normalize(in_pos - camera.camera_pos);

    // two-side
    if ((mat_info.is_two_sided == 1) && dot(view_dir, normal) > 0.f)
        normal = -normal;

    GSurface o_surface = GetEmptyMaterial();
    FillWithInstanceUniforms(o_surface, mat_info, final_uv);

    out_gbuffer_basecolor_metallic = vec4(o_surface.base_color, o_surface.metallic);
    out_gbuffer_normal_depth       = vec4(normal, gl_FragCoord.z);
    out_gbuffer_emmisive_roughness = vec4(o_surface.emissive, o_surface.roughness);

    vec2 cur_ndc       = in_ss_pos.xy / in_ss_pos.w;
    vec2 prev_ndc      = in_pre_ss_pos.xy / in_pre_ss_pos.w;
    out_gbuffer_motion = vec4((cur_ndc - prev_ndc) * 0.5f, float(in_instance_index), o_surface.eta);
}