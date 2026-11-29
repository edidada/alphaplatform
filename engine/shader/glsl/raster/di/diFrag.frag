#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "function.glsl"
#include "../include/microfacet.glsl"

layout(location = 0) in vec2 in_uv;

layout(location = 0) out vec4 out_diffuse;
layout(location = 1) out vec4 out_specular;

// layout(push_constant) uniform DIPushConstant {
//     uint  light_count;
//     uint  debug_mode;
//     float light_intensity_scale;
//     float min_bias;
//     float max_bias;
//     uint  max_lod;
//     float ibl_scale_ratio;
// };

// layout(set = 0, binding = 0) readonly buffer LightsUniformBuffer {
//     RasterPointLight light_data[];
// };
// layout(set = 0, binding = 1) uniform DICameraBuffer {
//     GlobalCamera camera;
// };

// layout(set = 1, binding = 0) uniform sampler2D base_color_metallic_attach;
// layout(set = 1, binding = 1) uniform sampler2D normal_depth_attach;
// layout(set = 1, binding = 2) uniform sampler2D emissive_roughness_attach;
// layout(set = 1, binding = 3) uniform sampler2D motion_attach;

// layout(set = 2, binding = 0) uniform samplerCube[] shadowmap;

layout(set = 3, binding = 0) uniform samplerCube skybox;
layout(set = 3, binding = 1) uniform samplerCube irradiance_map;
layout(set = 3, binding = 2) uniform samplerCube prefiltered_cubemap;
layout(set = 3, binding = 3) uniform sampler2D brdf_lut;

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

    vec3  ibl_diffuse        = vec3(0.f);
    vec3  ibl_specular       = vec3(0.f);
    float ibl_shading_factor = 1.f;

    // lighting
    vec3 world_pos = WorldPosFromDepth(depth, in_uv, camera.inv_vp);

    float view_dist   = length(camera.camera_pos - world_pos);
    vec3  view_dir    = normalize(camera.camera_pos - world_pos);
    vec3  reflect_dir = -normalize(reflect(view_dir, normal));

    vec3 refract_dir = normalize(refract(view_dir, vec3(-normal.x, normal.y, -normal.z), 1.f / eta));

    PBRShadingInfo shading_info;
    shading_info.NdotV     = clamp(abs(dot(normal, view_dir)), 0.001f, 1.f);
    shading_info.F0        = mix(vec3(0.04f), base_color, metallic);
    shading_info.metallic  = metallic;
    shading_info.roughness = roughness;
    shading_info.diffuse   = base_color;

    IBLEnvShading(shading_info, -normal, -reflect_dir, refract_dir, transmittance, ibl_diffuse, ibl_specular);// ibl specified

    vec3 radiance  = vec3(1.f);
    vec3 light_dir = vec3(0.f);
    vec3 half_vec  = vec3(0.f);

    float attenuation = 1.f;

    vec3 diffuse  = vec3(0.f);
    vec3 specular = vec3(0.f);
    for (uint i = 0; i < point_light_count; ++i) {
        vec3 diff = vec3(0.f);
        vec3 spec = vec3(0.f);

        RasterPointLight light = light_data[i];

        // calculate per-light radiance
        float dist  = length(light.position - world_pos);
        attenuation = 1.f / (dist * dist);

        radiance  = light.radiance * attenuation * light_intensity_scale;
        light_dir = normalize(light.position - world_pos);
        half_vec  = normalize(light_dir + view_dir);

        if (dot(normal, light_dir) < 0.f || dot(normal, view_dir) < 0.f)
            continue;

        shading_info.NdotL = clamp(dot(normal, light_dir), Epsilon, 1.f);
        shading_info.NdotH = clamp(dot(normal, half_vec), Epsilon, 1.f);
        shading_info.LdotH = clamp(dot(light_dir, half_vec), Epsilon, 1.f);
        shading_info.VdotH = clamp(dot(view_dir, half_vec), Epsilon, 1.f);

        // Cook-Torrance BRDF
        CookTorranceBRDF(shading_info, radiance, diff, spec);

        // shadow
        // float bias = max(0.004f * (1.f - dot(normal, light_dir)), 0.00075f);
        float bias = max(max_bias * (1.f - shading_info.NdotL), min_bias);
        // bias       = dot(normal, light_dir) < 0 ? -bias : bias;

        float disk_radius = (1.f + (view_dist / camera.far_plane)) / 25.f;
        float shadow      = PCF_Filter(light.position, world_pos, bias, i, disk_radius);

        ibl_shading_factor *= (1.2f - shadow);
        diff *= (1.f - shadow);
        spec *= (1.f - shadow);

        diffuse += diff;
        specular += spec;
    }
    for (uint i = 0; i < dir_light_count; ++i) {
        RasterDirLight light = dir_light_data[i];
        
        vec3 light_dir = -normalize(light.direction);
        vec3 radiance = light.radiance * light_intensity_scale;

        vec3 halfVec = normalize(light_dir + view_dir);
        shading_info.NdotL = max(dot(normal, light_dir), 0.0);
        shading_info.NdotH = clamp(dot(normal, half_vec), Epsilon, 1.f);
        shading_info.LdotH = clamp(dot(light_dir, half_vec), Epsilon, 1.f);
        shading_info.VdotH = clamp(dot(view_dir, half_vec), Epsilon, 1.f);

        vec3 diff = vec3(0.0);
        vec3 spec = vec3(0.0);
        CookTorranceBRDF(shading_info, radiance, diff, spec);

        float shadow = 0.0;
        float bias = max(max_bias * (1.f - shading_info.NdotL), min_bias);

        shadow = CalcCascadeShadow(light, world_pos, bias, int(i));

        // ibl_shading_factor *= (1.2f - shadow);

        diffuse += diff * (1.0 - shadow);
        specular += spec * (1.0 - shadow);
    }
    for (uint i = 0; i < spot_light_count; ++i) {
        vec3 diff = vec3(0.f);
        vec3 spec = vec3(0.f);

        RasterSpotLight light = spot_light_data[i];
        light_dir = normalize(light.position - world_pos);
        half_vec  = normalize(light_dir + view_dir);

        float dist  = length(light.position - world_pos);
        if (dist > light.falloffRadius) continue;

        // calculate per-light radiance
        float d_over_L = dist / light.falloffRadius;
        float falloff_factor = pow(clamp(1.0 - pow(d_over_L, 4.0), 0.0, 1.0), 2.0);
        attenuation = falloff_factor / (dist * dist + 1.0);
        float theta = dot(light_dir, normalize(-light.direction));
        float inner_cone_cos = cos(light.coneAngleRadian);
        float outer_cone_cos = cos(light.coneAngleRadian + light.penumbraAngleRadian);
        float spot_attenuation = smoothstep(outer_cone_cos, inner_cone_cos, theta);
        attenuation *= spot_attenuation;
        radiance  = light.radiance * attenuation * light_intensity_scale;

        if (dot(normal, light_dir) < 0.f || dot(normal, view_dir) < 0.f)
            continue;

        shading_info.NdotL = clamp(dot(normal, light_dir), Epsilon, 1.f);
        shading_info.NdotH = clamp(dot(normal, half_vec), Epsilon, 1.f);
        shading_info.LdotH = clamp(dot(light_dir, half_vec), Epsilon, 1.f);
        shading_info.VdotH = clamp(dot(view_dir, half_vec), Epsilon, 1.f);

        // Cook-Torrance BRDF
        CookTorranceBRDF(shading_info, radiance, diff, spec);

        // shadow
        // float bias = max(0.004f * (1.f - dot(normal, light_dir)), 0.00075f);
        float bias = max(max_bias * (1.f - shading_info.NdotL), min_bias);
        // bias       = dot(normal, light_dir) < 0 ? -bias : bias;

        float disk_radius = (1.f + (view_dist / camera.far_plane)) / 25.f;
        float shadow      = CalSpotShadow(light.position, world_pos, bias, i, disk_radius, light.falloffRadius);

        // ibl_shading_factor *= (1.2f - shadow);
        diff *= (1.f - shadow);
        spec *= (1.f - shadow);

        diffuse += diff;
        specular += spec;
    }

    ibl_diffuse *= clamp(ibl_shading_factor, 0.05f, 0.15f) * ibl_scale_ratio;
    ibl_specular *= clamp(ibl_shading_factor, 0.05f, 0.15f) * ibl_scale_ratio;

    // vec3 debug_color = VisualizeCascade(world_pos);
    vec3 debug_color = vec3(1.0f, 1.0f, 1.0f);
    out_diffuse  = vec4(clamp((diffuse + ibl_diffuse)*debug_color, 0.f, 1.f), 1.f);
    out_specular = vec4(clamp((specular + emissive + ibl_specular)*debug_color, 0.f, 1.f), 1.f);
}