#ifndef RASTER_LIGHT_FUNCTION
#define RASTER_LIGHT_FUNCTION

#include "common.glsl"
#include "../include/fresnel.glsl"
#include "../include/function.glsl"
#include "../shadow/common.glsl"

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

    // sample method1: possion soft pcf
    
    // float random_angle = random(gl_FragCoord.xy) * 2.0 * M_PIf;
    // mat2 rotation_matrix = mat2(cos(random_angle), -sin(random_angle), sin(random_angle), cos(random_angle));

    // for (int i = 0; i < POISSON_SAMPLES; ++i) {
    //     vec2 offset = rotation_matrix * POISSON_DISK[i] * filter_radius * texelSize;
        
    //     vec3 sampling_info = vec3(projCoords.xy + offset, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2));
    //     float pcfDepth = texture(cascade_shadowmap, sampling_info).r;
    //     vec2 xy_adj = vec2((projCoords.x + offset.x), (projCoords.y + offset.y));
    //     vec3 sampling_info_adj = vec3(xy_adj, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2 + 1));
    //     float pcfDepth_adj = texture(cascade_shadowmap, sampling_info_adj).r;

    //     // shadow +=  projCoords.z;
        
    //     shadow += projCoords.z - bias > pcfDepth ? 1.0 : (pcfDepth_adj + bias >= 1.0f? 0.0: 1.0);
    //     // shadow +=  projCoords.z > pcfDepth ? 1.0 : 0.0;
    // }
    // return shadow / float(POISSON_SAMPLES);

    // hard shadow
    vec3 sampling_info = vec3(projCoords.xy, float(light_index * MAX_CASCADES * 2 + cascade_layer_index * 2));
    float pcfDepth = texture(cascade_shadowmap, sampling_info).r;
    
    shadow += projCoords.z - bias * 0.5> pcfDepth ? 1.0 : 0.0;
    
    return shadow;
}

float CalcCascadeShadow(RasterDirLight light, vec3 worldPos, float bias, int index) {
    vec4 viewSpacePos = camera.view * vec4(worldPos, 1.0);
    float viewDepth = abs(viewSpacePos.z);

    // 1. Find the correct cascade index for the current fragment depth
    int cascadeIndex = 0;
    for (int i = 0; i < MAX_CASCADES - 1; ++i) {
        if (viewDepth > cascadeSplits[i]) {
            cascadeIndex = i + 1;
        }
    }

    // 2. Define the blend range as a fraction of the cascade's total depth
    const float blend_fraction = 0.00f; // Use a larger blend zone, e.g., 15%
    float cascadeStartDist = (cascadeIndex == 0) ? 0.01f : cascadeSplits[cascadeIndex - 1];
    float cascadeEndDist = cascadeSplits[cascadeIndex];
    float cascadeDepthRange = cascadeEndDist - cascadeStartDist;
    float blendRange = cascadeDepthRange * blend_fraction;

    // 3. Sample the shadow from the current cascade
    // We always need this value
    float curBias = bias * (1.0f / (cascadeIndex+ 1.0f));
    float shadowCurrent = SampleCascade(light, worldPos, curBias, index, cascadeIndex, 0.8f);

    return shadowCurrent;

    // 4. Check for blending with the PREVIOUS cascade (Fade In)
    float blendStart_FadeIn = cascadeStartDist;
    float blendEnd_FadeIn = cascadeStartDist + blendRange;

    if (cascadeIndex > 0 && viewDepth < blendEnd_FadeIn) {
        float alpha = smoothstep(blendStart_FadeIn, blendEnd_FadeIn, viewDepth);
        
        float prevBias = bias * (1.0f / ((cascadeIndex - 1) + 1.0f));
        float shadowPrevious = SampleCascade(light, worldPos, prevBias, index, cascadeIndex - 1, 0.8f);
        
        return mix(shadowPrevious, shadowCurrent, alpha);
    }

    // 5. Check for blending with the NEXT cascade (Fade Out)
    float blendStart_FadeOut = cascadeEndDist - blendRange;
    float blendEnd_FadeOut = cascadeEndDist;

    if (cascadeIndex < MAX_CASCADES - 1 && viewDepth > blendStart_FadeOut) {
        float alpha = smoothstep(blendStart_FadeOut, blendEnd_FadeOut, viewDepth);

        float nextBias = 0.0f;
        float shadowNext = SampleCascade(light, worldPos, nextBias, index, cascadeIndex + 1, 0.8f);

        return mix(shadowCurrent, shadowNext, alpha);
    }
    
    // 6. If not in any blend zone, return the current shadow
    return shadowCurrent;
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

float ShadowFactor(vec3 light_pos, vec3 frag_pos, float bias, uint index, float radius) {
    float shadow = 0.f;

    vec3  frag_to_light = frag_pos - light_pos;
    float current_depth = length(frag_to_light);

    for (uint i = 0; i < pcf_samples; ++i) {
        float closest_depth = texture(shadowmap[index], frag_to_light + SampleOffsetDirections[i] * 0.3f * radius).r;
        closest_depth       = (closest_depth + bias) * camera.far_plane;
        if (current_depth > closest_depth)
            shadow += 1.f;
    }

    return shadow / float(pcf_samples);
    // float samples = 4.f;
    // float offset  = 0.1f;
    // for (float x = -offset; x < offset; x += offset / (samples * 0.5)) {
    //     for (float y = -offset; y < offset; y += offset / (samples * 0.5)) {
    //         for (float z = -offset; z < offset; z += offset / (samples * 0.5)) {
    //             float closest_depth = texture(shadowmap[index], frag_to_light + vec3(x, y, z)).r;
    //             closest_depth *= camera.far_plane;// Undo mapping [0;1]
    //             if (current_depth - bias > closest_depth)
    //                 shadow += 1.f;
    //         }
    //     }
    // }
    // return shadow / (samples * samples * samples);
}

#endif