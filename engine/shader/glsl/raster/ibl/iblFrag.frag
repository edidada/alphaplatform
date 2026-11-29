#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "function.glsl"

layout(location = 0) in vec2 in_uv;

layout(location = 0) out vec4 out_diffuse;
layout(location = 1) out vec4 out_specular;
layout(location = 2) out vec4 out_indirect_diffuse;
layout(location = 3) out float out_ao;

// layout(push_constant) uniform IBLPushConstant {
//     uint max_lod;
//     uint light_count;
//     uint debug_mode;
// };

// layout(set = 0, binding = 0) readonly buffer LightsUniformBuffer {
//     RasterPointLight light_data[];
// };
// layout(set = 0, binding = 1) uniform IBLCameraBuffer {
//     GlobalCamera camera;
// };

// layout(set = 1, binding = 0) uniform sampler2D base_color_metallic_attach;
// layout(set = 1, binding = 1) uniform sampler2D normal_depth_attach;
// layout(set = 1, binding = 2) uniform sampler2D emissive_roughness_attach;
// layout(set = 1, binding = 3) uniform sampler2D motion_attach;

layout(set = 2, binding = 0) uniform samplerCube skybox;
layout(set = 2, binding = 1) uniform samplerCube irradiance_map;
layout(set = 2, binding = 2) uniform samplerCube prefiltered_cubemap;
layout(set = 2, binding = 3) uniform sampler2D brdf_lut;

vec3 IBLEnvShading(const in PBRShadingInfo shading_info, vec3 n, vec3 r, vec3 r_refract, vec3 transmittance, inout vec3 diffuse, inout vec3 specular) {
    float lod                = shading_info.roughness * max_lod;
    vec3  brdf               = texture(brdf_lut, vec2(shading_info.NdotV, shading_info.roughness)).rgb;
    vec3  diffuse_irradiance = texture(irradiance_map, n).rgb;
    diffuse                  = shading_info.diffuse * diffuse_irradiance;

    vec3 specular_irradiance = texture(prefiltered_cubemap, r, lod).rgb;
    vec3 F                   = F_SchlickR(max(shading_info.NdotV, 0.f), shading_info.F0, shading_info.roughness);
    specular                 = specular_irradiance * (F * brdf.x + brdf.y) * (1.f - transmittance);

    vec3 kd = 1.f - F;
    kd *= (1.f - shading_info.metallic);

    vec3 specular_transmit = texture(prefiltered_cubemap, r_refract, lod).rgb;

    specular += transmittance * specular_transmit;

    return kd * diffuse + specular;
}

void main() {
    // visibility
    vec4 info   = texture(motion_attach, in_uv);
    int  ins_id = int(info.z) - 1;

    if (ins_id < 0)
        discard;

    vec4 basecolor_metallic = texture(base_color_metallic_attach, in_uv);
    vec4 normal_depth       = texture(normal_depth_attach, in_uv);
    vec4 emissive_roughness = texture(emissive_roughness_attach, in_uv);

    vec3  base_color = basecolor_metallic.xyz;
    float metallic   = basecolor_metallic.w;
    vec3  normal     = normal_depth.xyz;
    float depth      = normal_depth.w;
    vec3  emissive   = emissive_roughness.xyz;
    float roughness  = emissive_roughness.w;
    vec2  motion     = info.xy;
    float eta        = info.w;

    vec3 transmittance = vec3(0.f);
    if (eta != 1.f)
        transmittance = vec3(1.f);

    if (depth <= Epsilon)
        return;

    // lighting
    vec3 result    = emissive;
    vec3 world_pos = WorldPosFromDepth(depth, in_uv, camera.inv_vp);

    vec3 view_dir    = normalize(camera.camera_pos - world_pos);
    vec3 reflect_dir = normalize(reflect(view_dir, normal));

    vec3 refract_dir = normalize(refract(view_dir, vec3(-normal.x, normal.y, -normal.z), 1.f / eta));

    PBRShadingInfo shading_info;
    shading_info.NdotV     = clamp(abs(dot(normal, view_dir)), 0.001f, 1.f);
    shading_info.F0        = mix(vec3(0.04f), base_color, metallic);
    shading_info.metallic  = metallic;
    shading_info.roughness = roughness;
    shading_info.diffuse   = base_color;

    vec3 diffuse  = vec3(0.f);
    vec3 specular = vec3(0.f);
    result += IBLEnvShading(shading_info, -normal, reflect_dir, refract_dir, transmittance, diffuse, specular);// ibl specified

    // for (uint i = 0; i < light_count; ++i) {
    // Light light = light_data[i];
    // result += base_color.xyz * ApplyLight(light, world_pos, normal);
    // }

    out_diffuse          = vec4(clamp(diffuse, 0.f, 1.f), 1.f);
    out_specular         = vec4(clamp(specular, 0.f, 1.f), 1.f);
    out_indirect_diffuse = vec4(0.f);
    out_ao               = 0.f;
}