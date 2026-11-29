#ifndef GLOBAL_RESOURCE
#define GLOBAL_RESOURCE
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "helperFunction.glsl"
#include "packing.glsl"
#include "material.glsl"

layout(buffer_reference, scalar) buffer Vertices { Vertex v[]; };               // Positions of an object
layout(buffer_reference, scalar) buffer Indices { ivec3 i[]; };                 // Triangle indices
layout(buffer_reference, scalar) buffer InstanceUniforms { InstanceUniform m; };// Array of all materials on an object

// clang-format off
#ifdef INSTANCE_ACCESS_ENABLE
#   ifdef HWRT_ENABLE
#       define BIND_INDEX 0
#   else
#       define BIND_INDEX -1
#   endif
#else
#   define BIND_INDEX -6
#endif

#ifdef INSTANCE_ACCESS_ENABLE

#   ifdef HWRT_ENABLE
layout(set = 0, binding = 0) uniform accelerationStructureEXT tlas;
#   endif // HWRT_ENABLE

layout(set = 0, binding = BIND_INDEX + 1) uniform sampler2D[] global_srgba8_sampler;
layout(set = 0, binding = BIND_INDEX + 2) uniform sampler2D[] global_rgba8_sampler;
layout(set = 0, binding = BIND_INDEX + 3) uniform sampler2D[] global_rgba32_sampler;
layout(set = 0, binding = BIND_INDEX + 4, scalar) readonly buffer InstanceArray { Instance instances[]; };
layout(set = 0, binding = BIND_INDEX + 5, scalar) readonly buffer LightGroup { Light lights_list[]; };

#endif // INSTANCE_ACCESS_ENABLE

layout(set = 0, binding = BIND_INDEX + 6, rgba32f) uniform image2D debug_image;
layout(set = 0, binding = BIND_INDEX + 7) readonly buffer GlobalConstantBuffer { GlobalConstant g_const; };
layout(set = 0, binding = BIND_INDEX + 8, scalar) buffer GlobalParametersBuffer { GlobalParameters g_param; };

#if (GBUFFER_ACCESS_FLAGS & GBUFFER_ACCESS_FLAG_READ)
layout(set = 0, binding = BIND_INDEX +  9) uniform sampler2D  vbuffer;
layout(set = 0, binding = BIND_INDEX + 10) uniform sampler2D  depth_buffer;
layout(set = 0, binding = BIND_INDEX + 11) uniform sampler2D  position_buffer;
layout(set = 0, binding = BIND_INDEX + 12) uniform usampler2D normal_buffer;
layout(set = 0, binding = BIND_INDEX + 13) uniform sampler2D  motion_buffer;
layout(set = 0, binding = BIND_INDEX + 14) uniform sampler2D  pre_depth_buffer;
layout(set = 0, binding = BIND_INDEX + 15) uniform sampler2D  pre_position_buffer;
layout(set = 0, binding = BIND_INDEX + 16) uniform usampler2D pre_normal_buffer;
layout(set = 0, binding = BIND_INDEX + 17) uniform sampler2D  emissive_buffer;

#elif (GBUFFER_ACCESS_FLAGS & GBUFFER_ACCESS_FLAG_WRITE)
layout(set = 0, binding = BIND_INDEX +  9, rgba32f) uniform image2D  vbuffer;
layout(set = 0, binding = BIND_INDEX + 10, r32f)    uniform image2D  depth_buffer;
layout(set = 0, binding = BIND_INDEX + 11, rgba32f) uniform image2D  position_buffer;
layout(set = 0, binding = BIND_INDEX + 12, r32ui)   uniform uimage2D normal_buffer;
layout(set = 0, binding = BIND_INDEX + 13, rgba32f) uniform image2D  motion_buffer;
layout(set = 0, binding = BIND_INDEX + 14, r32f)    uniform image2D  pre_depth_buffer;
layout(set = 0, binding = BIND_INDEX + 15, rgba32f) uniform image2D  pre_position_buffer;
layout(set = 0, binding = BIND_INDEX + 16, r32ui)   uniform uimage2D pre_normal_buffer;
layout(set = 0, binding = BIND_INDEX + 17, rgba32f) uniform image2D  emissive_buffer;
#endif

// clang-format on

vec2 GetSubpixelJitter(uvec2 pixel_id) {
    uint seed = tea(pixel_id.y * g_const.screen_size_x + pixel_id.x, g_const.frame_cnt);
    return g_const.sample_cnt < 1 ? vec2(0.5f) : vec2(rnd(seed), rnd(seed));
}

vec2 GetSubpixelJitter(uvec2 pixel_id, uint frame_cnt) {
    uint seed = tea(pixel_id.y * g_const.screen_size_x + pixel_id.x, frame_cnt);
    return g_const.sample_cnt < 1 ? vec2(0.5f) : vec2(rnd(seed), rnd(seed));
}

#ifdef INSTANCE_ACCESS_ENABLE
void FillWithInstanceUniforms(inout Surface o_surface, InstanceUniform material_info, vec2 tex) {
    o_surface.emissive = ((material_info.emissive_tex_id >= 0) ?
                              texture(global_srgba8_sampler[nonuniformEXT(material_info.emissive_tex_id)], tex).xyz :
                              vec3(1.f)) *
                         material_info.emissive.xyz;

    switch (material_info.material_type) {
        case EMatTypeDiffuse: {
            vec3 base_color = ((material_info.attrib0_tex_id >= 0) ?
                                   texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], tex).xyz :
                                   vec3(1.f)) *
                              material_info.mat_data0.xyz;

            SetSurfaceDiffuseAlbedo(o_surface, base_color);
        } break;
        case EMatTypeConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                 texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], tex).xyz :
                                 vec3(1.f)) *
                            Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            vec3 eta = ((material_info.attrib1_tex_id >= 0) ?
                            texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib1_tex_id)], tex).xyz :
                            vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib2_tex_id >= 0) ?
                          texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], tex).xyz :
                          vec3(1.f)) *
                     material_info.mat_data1.xyz;

            SetSurfaceConductorReflectance(o_surface, specular);
            SetSurfaceConductorEta(o_surface, eta);
            SetSurfaceConductorK(o_surface, k);
        } break;
        case EMatTypeRoughConductor: {
            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                 texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], tex).xyz :
                                 vec3(1.f)) *
                            Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data0.w));
            float alpha = ((material_info.attrib1_tex_id >= 0) ?
                               texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], tex).x :
                               1.f) *
                          material_info.mat_data1.w;
            vec3 eta = ((material_info.attrib2_tex_id >= 0) ?
                            texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib2_tex_id)], tex).xyz :
                            vec3(1.f)) *
                       material_info.mat_data0.xyz;
            vec3 k = ((material_info.attrib3_tex_id >= 0) ?
                          texture(global_rgba32_sampler[nonuniformEXT(material_info.attrib3_tex_id)], tex).xyz :
                          vec3(1.f)) *
                     material_info.mat_data1.xyz;

            SetSurfaceRoughConductorReflectance(o_surface, specular);
            SetSurfaceRoughConductorAlpha(o_surface, alpha);
            SetSurfaceRoughConductorEta(o_surface, eta);
            SetSurfaceRoughConductorK(o_surface, k);
        } break;
        case EMatTypeDielectric: {
            float eta = material_info.mat_data0.w;

            vec3 specular = ((material_info.attrib0_tex_id >= 0) ?
                                 texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], tex).xyz :
                                 vec3(1.f)) *
                            material_info.mat_data0.xyz;
            vec3 transmittance = ((material_info.attrib1_tex_id >= 0) ?
                                      texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], tex).xyz :
                                      vec3(1.f)) *
                                 material_info.mat_data1.xyz;

            SetSurfaceDielectricEta(o_surface, eta);
            SetSurfaceDielectricReflectance(o_surface, specular);
            SetSurfaceDielectricTransmittance(o_surface, transmittance);
        } break;
        case EMatTypeRoughPlastic: {
            float eta                      = material_info.mat_data0.x;
            float int_fdr                  = material_info.mat_data0.y;
            float specular_sampling_weight = material_info.mat_data0.z;
            float alpha                    = material_info.mat_data0.w;

            vec3 diffuse = ((material_info.attrib0_tex_id >= 0) ?
                                texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib0_tex_id)], tex).xyz :
                                vec3(1.f)) *
                           Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.x));
            vec3 specular = ((material_info.attrib1_tex_id >= 0) ?
                                 texture(global_srgba8_sampler[nonuniformEXT(material_info.attrib1_tex_id)], tex).xyz :
                                 vec3(1.f)) *
                            Unpack_R8G8B8_UFLOAT(floatBitsToUint(material_info.mat_data1.y));

            alpha *= ((material_info.attrib2_tex_id >= 0) ?
                          texture(global_rgba8_sampler[nonuniformEXT(material_info.attrib2_tex_id)], tex).x :
                          1.f);

            SetSurfaceRoughPlasticDiffuseReflectance(o_surface, diffuse);
            SetSurfaceRoughPlasticSpecularReflectance(o_surface, specular);
            SetSurfaceRoughPlasticEta(o_surface, eta);
            SetSurfaceRoughPlasticIntFdr(o_surface, int_fdr);
            SetSurfaceRoughPlasticSpecularSamplingWeight(o_surface, specular_sampling_weight);
            SetSurfaceRoughPlasticAlpha(o_surface, alpha);
        } break;
    }
}

Surface GetSurface(uint instance_id, uint primitive_id, vec3 bary, vec3 ray_o, bool rectify_normal) {
    Instance        instance      = instances[instance_id];
    Vertices        vertices      = Vertices(instance.vertex_address);
    Indices         indices       = Indices(instance.index_address);
    InstanceUniform material_info = InstanceUniforms(instance.material_address).m;

    ivec3 tri_index = indices.i[primitive_id];

    Vertex v0 = vertices.v[tri_index.x];
    Vertex v1 = vertices.v[tri_index.y];
    Vertex v2 = vertices.v[tri_index.z];

    vec3 normal = v0.normal * bary.x + v1.normal * bary.y + v2.normal * bary.z;
    normal      = normalize(vec3(vec4(normal, 0.f) * instance.to_model));

    vec3 position = v0.pos * bary.x + v1.pos * bary.y + v2.pos * bary.z;
    position      = vec3(instance.to_world * vec4(position, 1.f));

    vec3 ray_dir = position - ray_o;

    vec2 tex = v0.texcoord * bary.x + v1.texcoord * bary.y + v2.texcoord * bary.z;

    // two-side
    if (rectify_normal && material_info.is_two_sided == 1 && dot(normal, ray_dir) > 0)
        normal = -normal;

    int light_info_index = -1;
    if (instance.light_info_start_index >= 0)
        light_info_index = instance.light_info_start_index + int(primitive_id);

    Surface o_surface;
    FillWithInstanceUniforms(o_surface, material_info, tex);

    o_surface.world_pos        = position;
    o_surface.normal           = normal;
    o_surface.material_type    = material_info.material_type;
    o_surface.light_info_index = light_info_index;
    return o_surface;
}

Surface SampleSurface(uint instance_id, in vec2 xi, vec3 ray_o, bool rectify_normal, out float o_pdf) {
    Instance        instance      = instances[instance_id];
    Vertices        vertices      = Vertices(instance.vertex_address);
    Indices         indices       = Indices(instance.index_address);
    InstanceUniform material_info = InstanceUniforms(instance.material_address).m;

    uint primitive_id = UniformSampleArray(xi.x, instance.face_num);

    float cdf = float(primitive_id) * (1.f / instance.face_num);
    xi.x      = (xi.x - cdf) * instance.face_num;
    vec3 bary = UniformSampleTriangle(xi.x, xi.y);

    ivec3 tri_index = indices.i[primitive_id];

    Vertex v0 = vertices.v[tri_index.x];
    Vertex v1 = vertices.v[tri_index.y];
    Vertex v2 = vertices.v[tri_index.z];

    vec3 normal = v0.normal * bary.x + v1.normal * bary.y + v2.normal * bary.z;
    normal      = normalize(vec3(vec4(normal, 0.f) * instance.to_model));

    vec3 world_pos0 = vec3(instance.to_world * vec4(v0.pos, 1.f));
    vec3 world_pos1 = vec3(instance.to_world * vec4(v1.pos, 1.f));
    vec3 world_pos2 = vec3(instance.to_world * vec4(v2.pos, 1.f));

    vec3 position = world_pos0 * bary.x + world_pos1 * bary.y + world_pos2 * bary.z;
    vec2 tex      = v0.texcoord * bary.x + v1.texcoord * bary.y + v2.texcoord * bary.z;

    vec3 ray_dir = position - ray_o;
    if (rectify_normal && material_info.is_two_sided == 1 && dot(normal, ray_dir) > 0)
        normal = -normal;

    int light_info_index = -1;
    if (instance.light_info_start_index >= 0)
        light_info_index = instance.light_info_start_index + int(primitive_id);

    float area = length(cross(world_pos0 - world_pos1, world_pos2 - world_pos1)) * 0.5f;

    o_pdf = (1.f / area) * (1.f / instance.face_num);

    Surface o_surface;
    FillWithInstanceUniforms(o_surface, material_info, tex);

    o_surface.world_pos        = position;
    o_surface.normal           = normal;
    o_surface.material_type    = material_info.material_type;
    o_surface.light_info_index = light_info_index;
    return o_surface;
}

Light SelectLight(in float xi, in uint range_left, in uint range_right) {
    uint index = UniformSampleArray(xi, range_left, range_right);
    return lights_list[index];
}
#endif

#if (GBUFFER_ACCESS_FLAGS & GBUFFER_ACCESS_FLAG_READ)
#ifdef INSTANCE_ACCESS_ENABLE
Surface GetVBufferSurface(vec2 uv, vec3 ray_o) {
    vec4 visibility_info = texture(vbuffer, uv);
    uint instance_id     = uint(visibility_info.x);
    if (instance_id == 0) return GetEmptySurface();
    instance_id -= 1;
    uint primitive_id = uint(visibility_info.y);
    vec3 bary         = vec3(1.f - visibility_info.z - visibility_info.w, visibility_info.zw);

    Surface surface    = GetSurface(instance_id, primitive_id, bary, ray_o, true);
    surface.view_depth = texture(depth_buffer, uv).x;
    return surface;
}

bool GetVBufferSurface(vec2 uv, vec3 ray_o, out Surface o_surface) {
    vec4 visibility_info = texture(vbuffer, uv);
    uint instance_id     = uint(visibility_info.x);
    if (instance_id == 0) return false;
    instance_id -= 1;
    uint primitive_id = uint(visibility_info.y);
    vec3 bary         = vec3(1.f - visibility_info.z - visibility_info.w, visibility_info.zw);

    o_surface            = GetSurface(instance_id, primitive_id, bary, ray_o, true);
    o_surface.view_depth = texture(depth_buffer, uv).x;
    return true;
}
#endif
Surface GetGBufferSurface(vec2 uv) {
    Surface surface = GetEmptySurface();
    if (uv.x < 0.f || uv.x > 1.f || uv.y < 0.f || uv.y > 1.f)
        return surface;

    surface.view_depth = texture(depth_buffer, uv).x;
    if (surface.view_depth == s_backgroud_depth)
        return surface;

    surface.world_pos = texture(position_buffer, uv).xyz;
    surface.normal    = octToNdirUnorm32(texture(normal_buffer, uv).x);
    return surface;
}

Surface GetPreGBufferSurface(vec2 uv) {
    Surface surface = GetEmptySurface();
    if (uv.x < 0.f || uv.x > 1.f || uv.y < 0.f || uv.y > 1.f)
        return surface;

    surface.view_depth = texture(pre_depth_buffer, uv).x;
    if (surface.view_depth == s_backgroud_depth)
        return surface;

    surface.world_pos = texture(pre_position_buffer, uv).xyz;
    surface.normal    = octToNdirUnorm32(texture(pre_normal_buffer, uv).x);
    return surface;
}
#elif (GBUFFER_ACCESS_FLAGS & GBUFFER_ACCESS_FLAG_WRITE)
#ifdef INSTANCE_ACCESS_ENABLE
Surface GetVBufferSurface(ivec2 pixel_id, vec3 ray_o) {
    vec4 visibility_info = imageLoad(vbuffer, pixel_id);
    uint instance_id     = uint(visibility_info.x);
    if (instance_id == 0) return GetEmptySurface();
    instance_id -= 1;
    uint primitive_id = uint(visibility_info.y);
    vec3 bary         = vec3(1.f - visibility_info.z - visibility_info.w, visibility_info.zw);

    Surface surface    = GetSurface(instance_id, primitive_id, bary, ray_o, true);
    surface.view_depth = imageLoad(depth_buffer, pixel_id).x;
    return surface;
}
#endif
#endif

#endif