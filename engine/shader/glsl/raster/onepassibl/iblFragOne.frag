#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "function.glsl"

layout(location = 0) in vec3 in_pos;
layout(location = 1) in vec3 in_normal;
layout(location = 2) in vec3 in_tangent;
layout(location = 3) in vec2 in_texcoord;
layout(location = 4) flat in uint in_instance_index;

layout(location = 0) out vec4 out_diffuse;
layout(location = 1) out vec4 out_specular;

// layout(push_constant) uniform IBLPushConstant {
//     uint max_lod;
//     uint light_count;
//     uint debug_mode;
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

// layout(set = 1, binding = 1) readonly buffer InstanceTransformBuffer {
//     InstanceTransform instance_transform[];
// };

// layout(set = 1, binding = 2) uniform IBLCameraBuffer {
//     GlobalCamera camera;
// };

layout(set = 2, binding = 0) uniform samplerCube skybox;
layout(set = 2, binding = 1) uniform samplerCube irradiance_map;
layout(set = 2, binding = 2) uniform samplerCube prefiltered_cubemap;
layout(set = 2, binding = 3) uniform sampler2D brdf_lut;

vec3 IBLEnvShading(const in PBRShadingInfo shading_info, vec3 n, vec3 r, inout vec3 diffuse, inout vec3 specular) {
    float lod                = shading_info.roughness * max_lod;
    vec3  brdf               = texture(brdf_lut, vec2(shading_info.NdotV, shading_info.roughness)).rgb;
    vec3  diffuse_irradiance = texture(irradiance_map, n).rgb;
    diffuse                  = shading_info.diffuse * diffuse_irradiance;

    vec3 specular_irradiance = texture(prefiltered_cubemap, r, lod).rgb;
    vec3 F                   = F_SchlickR(max(shading_info.NdotV, 0.f), shading_info.F0, shading_info.roughness);
    specular                 = specular_irradiance * (F * brdf.x + brdf.y);

    vec3 kd = 1.f - F;
    kd *= (1.f - shading_info.metallic);

    return kd * diffuse + specular;
}

void main() {
    int ins_id = int(in_instance_index) - 1;

    if (ins_id < 0)
        discard;

    MaterialUniform mat_info = MaterialUniforms(instance_uniform[ins_id].material_address).mat;

    vec3 normal   = in_normal;
    vec3 view_dir = normalize(in_pos - camera.camera_pos);

    // two-side
    if ((mat_info.is_two_sided == 1) && dot(view_dir, normal) > 0.f)
        normal = -normal;

    GSurface o_surface = GetEmptyMaterial();
    FillWithInstanceUniforms(o_surface, mat_info, in_texcoord);

    // lighting
    vec3 result = o_surface.emissive;

    vec3 reflect_dir = normalize(reflect(-view_dir, normal));

    PBRShadingInfo shading_info;
    shading_info.NdotV     = clamp(abs(dot(normal, view_dir)), 0.001f, 1.f);
    shading_info.F0        = mix(vec3(0.04f), o_surface.base_color, o_surface.metallic);
    shading_info.metallic  = o_surface.metallic;
    shading_info.roughness = o_surface.roughness;
    shading_info.diffuse   = o_surface.base_color;

    vec3 diffuse  = vec3(0.f);
    vec3 specular = vec3(0.f);
    result += IBLEnvShading(shading_info, -normal, reflect_dir, diffuse, specular);// ibl specified

    out_diffuse  = vec4(clamp(diffuse, 0.f, 1.f), 1.f);
    out_specular = vec4(clamp(specular, 0.f, 1.f), 1.f);
}