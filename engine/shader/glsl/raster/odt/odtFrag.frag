#version 460
#extension GL_KHR_vulkan_glsl : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_GOOGLE_include_directive : enable
#extension GL_EXT_shader_explicit_arithmetic_types_int64 : require

#include "../include/common.glsl"
#include "../include/material.glsl"
#include "../include/light.glsl"
#include "../include/instance.glsl"
#include "../include/camera.glsl"
#include "../include/microfacet.glsl"
#include "function.glsl"


layout(location = 0) in vec3 in_pos;
layout(location = 1) in vec3 in_normal;
layout(location = 2) in vec3 in_tangent;
layout(location = 3) in vec2 in_texcoord;
layout(location = 4) in vec4 in_ss_pos;
layout(location = 5) in vec4 in_pre_ss_pos;
layout(location = 6) flat in uint in_instance_index;

// --- 输出 ---
layout(location = 0) out vec4 out_diffuse;
layout(location = 1) out vec4 out_specular;


void main() {
    int ins_id = int(in_instance_index) - 1;
    if (ins_id < 0) {
        discard;
    }

    MaterialUniform mat_info = MaterialUniforms(instance_uniform[ins_id].material_address).mat;
    // Deal with texuniform 
    vec2 base_uv;
    vec2 repeat_factor = mat_info.texrepeat;
    if ((mat_info.texuniform - 1) < 0.01) {
        //Use world space coord as tex coord
        // FIXME: this is a hack
        base_uv = in_pos.xz; 
        repeat_factor /= 2.0;
    } else {
        base_uv = in_texcoord;
    }
    vec2 final_uv = base_uv * repeat_factor;
    GSurface surface = GetEmptyMaterial();
    FillWithInstanceUniforms(surface, mat_info, final_uv);
    
    float alpha = mat_info.alpha;

    vec3 emissive = surface.emissive;

    vec3 world_pos = in_pos;
    vec3 normal    = normalize(in_normal);
    float view_dist   = length(camera.camera_pos - world_pos);
    vec3  view_dir    = normalize(camera.camera_pos - world_pos);
    // two-side
    if ((mat_info.is_two_sided == 1) && dot(view_dir, normal) < 0.f)
        normal = -normal;
    vec3  reflect_dir = -normalize(reflect(view_dir, normal));

    PBRShadingInfo shading_info;
    shading_info.NdotV     = max(dot(normal, view_dir), 0.0);
    shading_info.F0        = mix(vec3(0.04f), surface.base_color, surface.metallic);
    shading_info.metallic  = surface.metallic;
    shading_info.roughness = surface.roughness;
    shading_info.diffuse   = surface.base_color * (1.0 - surface.metallic);
    
    vec3 diffuse = vec3(0.0);
    vec3 specular = vec3(0.0);

    vec3  ibl_diffuse        = vec3(0.f);
    vec3  ibl_specular       = vec3(0.f);
    float ibl_shading_factor = 1.f;
    float transmittance = 1.0f;

    vec3 radiance  = vec3(1.f);
    vec3 light_dir = vec3(0.f);
    vec3 half_vec  = vec3(0.f);
    float attenuation = 1.f;


    // IBLEnvShading(shading_info, -normal, -reflect_dir, refract_dir, transmittance, ibl_diffuse, ibl_specular);// ibl specified
    
    // a. 点光源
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
        // float shadow      = PCF_Filter(light.position, world_pos, bias, i, disk_radius);
        float shadow = 0.0f;
        ibl_shading_factor *= (1.2f - shadow);
        diff *= (1.f - shadow);
        spec *= (1.f - shadow);

        diffuse += diff;
        specular += spec;
    }
    
    // b. 方向光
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

        // shadow = CalcCascadeShadow(light, world_pos, bias, int(i));
        shadow = 0.0f;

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
        // float shadow      = CalSpotShadow(light.position, world_pos, bias, i, disk_radius, light.falloffRadius);
        float shadow = 0.0f;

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
    out_diffuse  = vec4(clamp((diffuse + ibl_diffuse)*debug_color, 0.f, 1.f), alpha);
    out_specular = vec4(clamp((specular + emissive + ibl_specular)*debug_color, 0.f, 1.f), alpha);
}
