#include "../include/fresnel.glsl"
#include "../include/light.glsl"
#include "../include/function.glsl"
#include "common.glsl"


void FillWithInstanceUniforms(inout GSurface o_surface, MaterialUniform material_info, vec2 tex) {
    
    vec2 repeated_tex = tex ;

    o_surface.emissive = ((material_info.emissive_tex_id >= 0) ?
                             texture(global_srgba8_sampler[nonuniformEXT(material_info.emissive_tex_id)], repeated_tex).xyz :
                             vec3(1.f)) *
                         material_info.emissive.xyz;

    switch (material_info.material_type) {
        case EMatTypeDiffuse: {
            vec3 base_color = ((material_info.attrib0_tex_id >= 0) ?
                                   texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                   vec3(1.f)) *
                               material_info.mat_data0.xyz;
            o_surface.metallic   = 0.f;
            o_surface.base_color = base_color;
            o_surface.roughness  = 1.f;
        } break;
        case EMatTypeConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            vec3 eta = ((material_info.attrib1_tex_id >= 0) ?
                           texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                           vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib2_tex_id >= 0) ?
                         texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).xyz :
                         vec3(1.f)) *
                     material_info.mat_data1.xyz;
            o_surface.metallic   = 1.f;
            o_surface.base_color = FresnelConductorReflectance(eta, k, 1.f) * specular;
            o_surface.roughness  = 0.f;
        } break;
        case EMatTypeRoughConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            float alpha = ((material_info.attrib1_tex_id >= 0) ?
                               texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).x :
                               1.f) *
                          material_info.mat_data1.w;
            vec3 eta = ((material_info.attrib2_tex_id >= 0) ?
                           texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).xyz :
                           vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib3_tex_id >= 0) ?
                         texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib3_tex_id)], repeated_tex).xyz :
                         vec3(1.f)) *
                     material_info.mat_data1.xyz;

            o_surface.metallic   = 1.f;
            o_surface.base_color = FresnelConductorReflectance(eta, k, 1.f) * specular;
            o_surface.roughness  = alpha;
        } break;
        case EMatTypeDielectric: {
            float eta = material_info.mat_data0.w;

            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              material_info.mat_data0.xyz;
            vec3 transmittance = ((material_info.attrib1_tex_id >= 0) ?
                                       texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                                       vec3(1.f)) *
                                   material_info.mat_data1.xyz;

            o_surface.metallic      = 0.f;
            o_surface.base_color    = FresnelDielectricReflectance(eta, 1.f) * specular;
            o_surface.roughness     = 0.f;
            o_surface.transmittance = transmittance;
            o_surface.eta           = eta;
        } break;
        case EMatTypeRoughPlastic: {
            float eta                    = material_info.mat_data0.x;
            float int_fdr                = material_info.mat_data0.y;
            float specular_sampling_weight = material_info.mat_data0.z;
            float alpha                  = material_info.mat_data0.w;

            vec3 diffuse = ((material_info.attrib0_tex_id >= 0) ?
                               texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                               vec3(1.f)) *
                           Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.x));
            vec3 specular = ((material_info.attrib1_tex_id >= 0) ?
                                  texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                                  vec3(1.f)) *
                              Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.y));

            alpha *= ((material_info.attrib2_tex_id >= 0) ?
                          texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib2_tex_id)], repeated_tex).x :
                          1.f);

            vec3 base_diffuse  = diffuse * int_fdr * M_PIf;
            vec3 base_specular = specular * specular_sampling_weight * FresnelDielectricReflectance(eta, 1.f) * M_PIf;

            o_surface.metallic   = 0.f;
            o_surface.base_color = base_diffuse * (1.f - base_specular);
            o_surface.roughness  = alpha;
        } break;
        case EMatTypePrinciple: {
            vec3 base_color = ((material_info.attrib0_tex_id >= 0) ?
                                   texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], repeated_tex).xyz :
                                   vec3(1.f)) *
                               material_info.mat_data0.xyz;
            vec3 orm = ((material_info.attrib1_tex_id >= 0) ?
                            texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib1_tex_id)], repeated_tex).xyz :
                            vec3(0.f, 1.f, 0.f));
            o_surface.metallic   = orm.z;
            o_surface.base_color = base_color;
            o_surface.roughness  = orm.y;
        } break;
    }
}

float SampleCascade(RasterDirLight light, vec3 worldPos, float bias, int light_index, int cascade_layer_index, float filter_radius) {
    CascadedLightVP lightVP = lightSpaceMatrices[light_index];
    vec4 fragLightSpace = lightVP.light_vp[cascade_layer_index] * vec4(worldPos, 1.0);
    vec3 projCoords = fragLightSpace.xyz / fragLightSpace.w;
    projCoords.xy = projCoords.xy * 0.5 + 0.5;

    if (projCoords.z > 1.0) {
        return 0.0;
    }

    float shadow = 0.0f;
    vec2 texelSize = 1.0 / vec2(textureSize(cascade_shadowmap, 0).xy);
    
    float random_angle = random(gl_FragCoord.xy) * 2.0 * M_PIf;
    mat2 rotation_matrix = mat2(cos(random_angle), -sin(random_angle), sin(random_angle), cos(random_angle));

    for (int i = 0; i < POISSON_SAMPLES; ++i) {
        vec2 offset = rotation_matrix * POISSON_DISK[i] * filter_radius * texelSize;
        
        vec3 sampling_info = vec3(projCoords.xy + offset, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2));
        float pcfDepth = texture(cascade_shadowmap, sampling_info).r;
        vec2 xy_adj = vec2((projCoords.x + offset.x), (projCoords.y + offset.y));
        vec3 sampling_info_adj = vec3(xy_adj, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2 + 1));
        float pcfDepth_adj = texture(cascade_shadowmap, sampling_info_adj).r;

        // shadow +=  projCoords.z;
        
        shadow += projCoords.z - bias > pcfDepth ? 1.0 : (pcfDepth_adj + bias >= 1.0f? 0.0: 1.0);
        // shadow +=  projCoords.z > pcfDepth ? 1.0 : 0.0;
    }
    return shadow / float(POISSON_SAMPLES);

    // hard shadow
    // vec3 sampling_info = vec3(projCoords.xy, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2));
    // float pcfDepth = texture(cascade_shadowmap, sampling_info).r;
    
    // shadow += projCoords.z - bias * 0.5> pcfDepth ? 1.0 : 0.0;
    
    // return shadow;
}

float CalcCascadeShadow(RasterDirLight light, vec3 worldPos, float bias, int index) {
    vec4 viewSpacePos = camera.view * vec4(worldPos, 1.0);
    float viewDepth = abs(viewSpacePos.z);

    int cascadeIndex = 0;
    for (int i = 0; i < MAX_CASCADES-1; ++i) {
        if (viewDepth > cascadeSplits[i]) {
            cascadeIndex = i + 1;
        }
    }
    float cascadeStartDist = (cascadeIndex == 0) ? 0 : cascadeSplits[cascadeIndex - 1];
    float cascadeEndDist = cascadeSplits[cascadeIndex];
    
    float blendRange = (cascadeEndDist - cascadeStartDist) * 0.00f; 

    float alpha = smoothstep(cascadeStartDist, cascadeStartDist + blendRange, viewDepth);

    float filter_radius_current = 0.8;
    bias = bias * (1.0 / (cascadeIndex + 1));
    float shadowCurrent = SampleCascade(light, worldPos, bias, index, cascadeIndex, filter_radius_current);

    if (cascadeIndex > 0 && alpha < 1.0f) {
        float filter_radius_previous =  0.8;
        float shadowPrevious = SampleCascade(light, worldPos, bias, index, cascadeIndex - 1, filter_radius_previous);
        return mix(shadowPrevious, shadowCurrent, alpha);
    } else {
        return shadowCurrent;
    }
    
}

vec3 VisualizeCascade(vec3 worldPos) {
    vec4 viewSpacePos = camera.view * vec4(worldPos, 1.0);
    float viewDepth = abs(viewSpacePos.z);

    int cascadeIndex = 0;
    for (int i = 0; i < MAX_CASCADES-1; ++i) {
        if (viewDepth > cascadeSplits[i]) {
            cascadeIndex = i + 1;
        }
    }

    if (cascadeIndex == 0){
        return vec3(1.0f, 0.7f, 0.7f);
    }else if (cascadeIndex == 1){
        return vec3(0.7f, 1.0f, 0.7f);
    }else if (cascadeIndex == 2){
        return vec3(0.7f, 0.7f, 1.0f);
    }else return vec3(1.0f, 1.0f, 1.0f);
}

float CalSpotShadow(vec3 light_pos, vec3 frag_pos, float bias, uint index, float filter_radius, float farplane){
    float shadow = 0.f;
    vec3  frag_to_light = frag_pos - light_pos;
    float current_depth = length(frag_to_light);

    mat4 lightVP = spotLightSpaceMatrices[index];
    vec4 fragLightSpace = lightVP * vec4(frag_pos, 1.0);
    vec3 projCoords = fragLightSpace.xyz / fragLightSpace.w;
    projCoords.xy = projCoords.xy * 0.5 + 0.5;

    if (projCoords.z > 1.0) {
        return 0.0;
    }
    vec2 texelSize = 1.0 / vec2(textureSize(spot_shadowmap, 0).xy);
    
    float random_angle = random(gl_FragCoord.xy) * 2.0 * M_PIf;
    mat2 rotation_matrix = mat2(cos(random_angle), -sin(random_angle), sin(random_angle), cos(random_angle));

    for (int i = 0; i < POISSON_SAMPLES; ++i) {
        vec2 offset = rotation_matrix * POISSON_DISK[i] * filter_radius * texelSize;
        
        vec3 sampling_info = vec3(projCoords.xy + offset, float(index));
        float closest_depth_normalized = texture(spot_shadowmap, sampling_info).r;
        float closest_depth = closest_depth_normalized * farplane;
        shadow += current_depth - bias * 10.0f > closest_depth ? 1.0 : 0.0;
    }
    return shadow / float(POISSON_SAMPLES);
}


float PCF_Filter(vec3 light_pos, vec3 frag_pos, float bias, uint index, float filter_radius) {
    float shadow = 0.f;
    vec3  frag_to_light = frag_pos - light_pos;
    float current_depth = length(frag_to_light);

    // 为每个像素生成一个随机的旋转角度
    float random_angle = random(gl_FragCoord.xy) * 2.0 * M_PIf;
    float sin_angle = sin(random_angle);
    float cos_angle = cos(random_angle);
    mat2 rotation_matrix = mat2(cos_angle, -sin_angle, sin_angle, cos_angle);

    // 为点光源的3D采样构建一个切线空间
    // 我们需要一个垂直于光线方向的平面来应用2D偏移
    vec3 light_dir_normal = normalize(frag_to_light);
    vec3 tangent = normalize(cross(vec3(0.0, 1.0, 0.0), light_dir_normal));
    if (length(tangent) < 0.1) { // 处理光线方向与Y轴平行的情况
        tangent = normalize(cross(vec3(1.0, 0.0, 0.0), light_dir_normal));
    }
    vec3 bitangent = cross(light_dir_normal, tangent);

    for (int i = 0; i < POISSON_SAMPLES; ++i) {
        // 旋转2D泊松盘采样点
        vec2 rotated_offset = rotation_matrix * POISSON_DISK[i];

        // 将旋转后的2D偏移投影到3D切线空间，并用模糊半径缩放
        vec3 offset_3d = (tangent * rotated_offset.x + bitangent * rotated_offset.y) * filter_radius;

        // 使用偏移后的坐标进行采样
        float closest_depth_normalized = texture(shadowmap[index], frag_to_light + offset_3d).r;
        float closest_depth = closest_depth_normalized * camera.far_plane;
        
        if (current_depth - bias > closest_depth) {
            shadow += 1.f;
        }
    }

    return shadow / float(POISSON_SAMPLES);
}

GSurface GetEmptyMaterial() {
    GSurface surface;
    surface.base_color    = vec3(0.f);
    surface.metallic      = 0.f;
    surface.emissive      = vec3(0.f);
    surface.roughness     = 1.f;
    surface.transmittance = vec3(0.f);
    surface.eta           = 1.f;// air
    return surface;
}