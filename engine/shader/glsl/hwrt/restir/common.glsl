#ifndef RESTIR_COMMON
#define RESTIR_COMMON

#extension GL_GOOGLE_include_directive : enable

#define INSTANCE_ACCESS_ENABLE
#define HWRT_ENABLE
#define GBUFFER_ACCESS_FLAGS GBUFFER_ACCESS_FLAG_READ
#include "../include/global.glsl"
#include "../include/light.glsl"
#include "../include/material.glsl"

#define SS_RESERVOIR_BLOCK_SIZE 16

struct DIReservoir {
    uint  light_data;
    uint  light_uv;
    float weight_sum;
    float target_pdf;

    uint M;
    uint age;
    uint visibility;
    uint pad1;
};

DIReservoir GetEmptyDIReservoir() {
    DIReservoir reservoir;
    reservoir.light_data = INVALID_LIGHT_INFO_INDEX;
    reservoir.light_uv   = 0;
    reservoir.weight_sum = 0;
    reservoir.target_pdf = 0;
    reservoir.M          = 0;
    reservoir.age        = 0;
    reservoir.visibility = 0;
    reservoir.pad1       = 0;
    return reservoir;
}

bool IsDIReservoirValid(const DIReservoir reservoir) {
    return reservoir.light_data != INVALID_LIGHT_INFO_INDEX;
}

uint LoadDIReservoirLightInfoIndex(const DIReservoir reservoir) {
    return reservoir.light_data;
}

vec2 LoadDIReservoirLightSampleUV(const DIReservoir reservoir) {
    return Unpack_R16G16_UFLOAT(reservoir.light_uv);
}

float LoadDIReservoirInvPdf(const DIReservoir reservoir) {
    return reservoir.weight_sum;
}

bool LoadDIReservoirVisibility(const DIReservoir reservoir) {
    return reservoir.visibility != 0;
}

uint PixelIdToReservoirIndex(uvec2 id, uint offset, uint block_row_pitch) {
    uvec2 block_id = id / SS_RESERVOIR_BLOCK_SIZE;
    uvec2 inner_id = id % SS_RESERVOIR_BLOCK_SIZE;

    return offset +
           block_id.y * block_row_pitch +
           block_id.x * (SS_RESERVOIR_BLOCK_SIZE * SS_RESERVOIR_BLOCK_SIZE) +
           inner_id.y * SS_RESERVOIR_BLOCK_SIZE + inner_id.x;
}

float GetTargetPdf(Surface surface, LightSample light_sample, vec3 view_pos) {
    if (light_sample.solid_angle_pdf <= 0.f)
        return 0;

    vec3 tangent, bitangent;
    BuildONB(surface.normal, tangent, bitangent);
    vec3 local_wi = ToLocal(normalize(view_pos - surface.world_pos), surface.normal, tangent, bitangent);
    vec3 local_wo = ToLocal(normalize(light_sample.world_pos - surface.world_pos), surface.normal, tangent, bitangent);

    vec3 diffuse;
    vec3 specular;
    EvalSurfaceBsdf(surface, local_wi, local_wo, diffuse, specular);
    vec3 target_f = (diffuse + specular) * light_sample.radiance * max(0, local_wo.z) * (1.f / light_sample.solid_angle_pdf);
    return GetLuminance(target_f);
}

bool StreamSample(inout DIReservoir reservoir, uint light_index, vec2 light_uv, float xi, float target_pdf, float inv_source_pdf) {
    float ris_weight = target_pdf * inv_source_pdf;
    reservoir.M += 1;

    reservoir.weight_sum += ris_weight;

    bool selected = xi * reservoir.weight_sum < ris_weight;
    if (selected) {
        reservoir.light_data = light_index;
        reservoir.light_uv   = Pack_R16G16_UFLOAT(light_uv);
        reservoir.target_pdf = target_pdf;
    }
    return selected;
}

bool DIReservoirCombine(inout DIReservoir reservoir, DIReservoir new_reservoir, float xi, float target_pdf) {
    float ris_weight = target_pdf * new_reservoir.weight_sum * new_reservoir.M;
    reservoir.M += new_reservoir.M;
    reservoir.weight_sum += ris_weight;

    bool selected = xi * reservoir.weight_sum < ris_weight;
    if (selected) {
        reservoir.light_data = new_reservoir.light_data;
        reservoir.light_uv   = new_reservoir.light_uv;
        reservoir.target_pdf = target_pdf;
        reservoir.age        = new_reservoir.age;
    }
    return selected;
}

void FinalizeResampling(inout DIReservoir reservoir, float normalization_denominator, float normalization_numerator) {
    float denominator = reservoir.target_pdf * normalization_denominator;

    reservoir.weight_sum = (denominator == 0.f) ? 0.f : ((reservoir.weight_sum * normalization_numerator) / denominator);
}

void FinalizeResampling(inout DIReservoir reservoir, float normalization_denominator) {
    FinalizeResampling(reservoir, normalization_denominator, 1.f);
}

#endif