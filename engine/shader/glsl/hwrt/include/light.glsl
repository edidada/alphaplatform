#ifndef LIGHT_COMMON
#define LIGHT_COMMON
#extension GL_GOOGLE_include_directive : enable

#include "common.glsl"
#include "packing.glsl"

const uint ETriangle = 0;
// const uint EDirectional = 1;
// const uint EConstEvn    = 2;

uint GetLightType(LightInfo info) {
    uint type = (info.type_and_normalized_radiance >> s_light_type_shift) & s_light_type_mask;
    return type;
}

float UnpackLightRadiance(uint log_radiance) {
    if (log_radiance == 0) return 0;
    return exp2((float(log_radiance - 1) / 65534.0) *
                    (s_light_max_log2_radiance - s_light_min_log2_radiance) +
                s_light_min_log2_radiance);
}

vec3 UnpackLightColor(LightInfo info) {
    vec3  color    = Unpack_R8G8B8_UFLOAT(info.type_and_normalized_radiance & s_light_radiance_mask);
    float radiance = UnpackLightRadiance(info.log_radiance & 0xffff);
    return color * radiance;
}

void PackLightColor(vec3 radiance, inout LightInfo info) {
    float intensity = max(radiance.r, max(radiance.g, radiance.b));

    if (intensity > 0.0) {
        float log_radiance = (log2(intensity) - s_light_min_log2_radiance) /
                             (s_light_max_log2_radiance - s_light_min_log2_radiance);
        log_radiance = clamp(log_radiance, 0.f, 1.f);

        uint  packed_radiance   = min(uint(ceil(log_radiance * 65534.0)) + 1, 0xffffu);
        float unpacked_radiance = UnpackLightRadiance(packed_radiance);

        vec3 normalized_radiance = clamp(radiance.rgb / unpacked_radiance, 0.f, 1.f);

        info.log_radiance |= packed_radiance;
        info.type_and_normalized_radiance |= (Pack_R8G8B8_UFLOAT(normalized_radiance) & s_light_radiance_mask);
    }
}

LightInfo ConstructLightInfo(vec4 data1, vec4 data2) {
    LightInfo info;
    info.center                       = data1.xyz;
    info.type_and_normalized_radiance = uint(data1.w);
    info.direction1                   = uint(data2.x);
    info.direction2                   = uint(data2.y);
    info.scalars                      = uint(data2.z);
    info.log_radiance                 = uint(data2.w);
    return info;
}

TriangleLight UnpackTriangleLight(in LightInfo info) {
    TriangleLight light;

    vec2 edge_length = Unpack_R16G16_UFLOAT(info.scalars);
    light.edge1      = octToNdirUnorm32(info.direction1) * edge_length.x;
    light.edge2      = octToNdirUnorm32(info.direction2) * edge_length.y;
    light.base       = info.center - (light.edge1 + light.edge2) / 3.f;
    light.radiance   = UnpackLightColor(info);

    vec3  normal = cross(light.edge1, light.edge2);
    float len    = length(normal);
    if (len > 0.f) {
        light.normal = normal / len;
        light.area   = 0.5f * len;
    } else {
        light.normal = vec3(0.f);
        light.area   = 0.f;
    }
    return light;
}

vec2 SampleLightUV(in LightInfo light_info, in vec2 xi) {
    vec2 uv         = vec2(0.f);
    uint light_type = GetLightType(light_info);
    // switch (light_type) {
    //     case ETriangle: {
    vec3 bary = UniformSampleTriangle(xi.x, xi.y);
    uv        = bary.yz;
    //     } break;
    // }
    return uv;
}

LightSample CalculateLightSample(in LightInfo light_info, in vec2 uv, in vec3 surface_pos) {
    uint        light_type   = GetLightType(light_info);
    LightSample light_sample = GetEmptyLightSample();
    // switch (light_type) {
    //     case ETriangle: {
    TriangleLight light    = UnpackTriangleLight(light_info);
    vec3          bary     = vec3(1.f - uv.x - uv.y, uv.x, uv.y);
    light_sample.world_pos = light.base + light.edge1 * bary.y + light.edge2 * bary.z;
    light_sample.normal    = light.normal;
    light_sample.radiance  = light.radiance;

    vec3  L    = light_sample.world_pos - surface_pos;
    float dist = length(L);
    L /= dist;

    float LNoL = dot(L, -light_sample.normal);

    if (LNoL < 0.0001f)
        light_sample.solid_angle_pdf = 0.f;
    else
        light_sample.solid_angle_pdf = (dist * dist) * (1.f / light.area) * (1.f / clamp(LNoL, 0.f, 1.f));

    //     } break;
    // }
    return light_sample;
}

#ifdef INSTANCE_ACCESS_ENABLE
LightSample SampleMeshLight(in Light light, in vec2 xi, in Surface surface) {
    float   area_pdf      = 0.f;
    Surface light_surface = SampleSurface(light.instance_id, xi, surface.world_pos, true, area_pdf);

    vec3 L = normalize(surface.world_pos - light_surface.world_pos);

    float NoL             = dot(surface.normal, L);
    float LNoL            = dot(light_surface.normal, -L);
    float solid_angle_pdf = 0.f;
    if (NoL > 0.f && LNoL > 0.f) {
        float dist      = length(surface.world_pos - light_surface.world_pos);
        solid_angle_pdf = dist * dist * area_pdf / abs(LNoL);
    }

    LightSample o_light_sample;
    o_light_sample.world_pos       = light_surface.world_pos;
    o_light_sample.normal          = light_surface.normal;
    o_light_sample.radiance        = light_surface.emissive;
    o_light_sample.solid_angle_pdf = solid_angle_pdf;
    return o_light_sample;
}

LightSample PresampleMeshLight(in Light light, in vec2 xi) {
    float   area_pdf      = 0.f;
    Surface light_surface = SampleSurface(light.instance_id, xi, vec3(0), false, area_pdf);

    LightSample o_light_sample;
    o_light_sample.world_pos       = light_surface.world_pos;
    o_light_sample.normal          = light_surface.normal;
    o_light_sample.radiance        = light_surface.emissive;
    o_light_sample.solid_angle_pdf = area_pdf;
    return o_light_sample;
}
#endif

// void LightSampleDirect(in Light light, in HitGeometry shade_geo, in vec2 xi, inout LightSamplingRecord record) {
//     switch (light.type) {
//         case EArea:
//             LightSampleDirectMesh(light, shade_geo, xi, record);
//             break;
//         case EDirectional: {
//             record.radiance = light.radiance;
//             record.wi       = normalize(-light.dir);
//             record.pos      = record.wi * MAX_FLOAT + shade_geo.position;
//             record.normal   = normalize(light.dir);
//             record.pdf      = 1.f;
//             record.dist     = MAX_FLOAT;
//             record.isDelta  = true;
//         } break;
//     }
// }

// void LightEvalMesh(in Light light, in HitGeometry emitGeo, inout LightSamplingRecord record) {
//     float LNoL = dot(emitGeo.normal, -record.wi);
//     record.pdf = 0.f;
//     if (LNoL > 0.f) {
//         Instance         instance   = instances.i[light.instanceId];
//         InstanceUniforms matUniform = InstanceUniforms(instance.materialAddress);
//         vec3             emissive   = texture(
//                             emissive_texture_sampler[nonuniformEXT(light.instanceId)], emitGeo.tex)
//                             .rgb *
//                         matUniform.m.emissiveFactor;

//         float dist      = record.dist;
//         record.pdf      = dist * dist / (LNoL * record.area) * (1.f / instance.face_num);
//         record.radiance = emissive;
//     }
// }

// void LightEval(in Light light, in HitGeometry emitGeo, inout LightSamplingRecord record) {
//     switch (light.type) {
//         case EArea:
//             LightEvalMesh(light, emitGeo, record);
//             break;
//         case EDirectional: {
//             record.pdf      = 0.f;
//             record.radiance = vec3(0.f);
//         } break;
//     }
// }

// void PresampleLightMesh(in Light light, in vec2 xi, inout LightSample lightSample) {
//     Instance instance       = instances.i[light.instanceId];
//     uint     sub_face_index = uint(clamp(xi.x * instance.face_num, 0, instance.face_num - 1));

//     float cdf = float(sub_face_index) * (1.f / instance.face_num);
//     xi.x      = (xi.x - cdf) * instance.face_num;

//     Vertices         vertices   = Vertices(instance.vertexAddress);
//     Indices          indices    = Indices(instance.indexAddress);
//     InstanceUniforms matUniform = InstanceUniforms(instance.materialAddress);

//     // Indices of the triangle
//     ivec3 ind = indices.i[sub_face_index];

//     // Vertex of the triangle
//     Vertex v0 = vertices.v[ind.x];
//     Vertex v1 = vertices.v[ind.y];
//     Vertex v2 = vertices.v[ind.z];

//     vec3 posWS0 = vec3(light.toWorld * vec4(v0.pos, 1.f));
//     vec3 posWS1 = vec3(light.toWorld * vec4(v1.pos, 1.f));
//     vec3 posWS2 = vec3(light.toWorld * vec4(v2.pos, 1.f));

//     vec3 norWS0 = vec3(light.normalToWorld * vec4(v0.normal, 0.f));
//     vec3 norWS1 = vec3(light.normalToWorld * vec4(v1.normal, 0.f));
//     vec3 norWS2 = vec3(light.normalToWorld * vec4(v2.normal, 0.f));

//     vec2 tex0 = v0.texcoord;
//     vec2 tex1 = v1.texcoord;
//     vec2 tex2 = v2.texcoord;

//     vec3 t        = UniformSampleTriangle(xi.x, xi.y);
//     vec3 position = posWS0 * t.x + posWS1 * t.y + posWS2 * t.z;
//     vec3 normal   = normalize(norWS0 * t.x + norWS1 * t.y + norWS2 * t.z);
//     vec2 tex      = tex0 * t.x + tex1 * t.y + tex2 * t.z;

//     vec3 emission = texture(emissive_texture_sampler[nonuniformEXT(light.instanceId)], tex).rgb * matUniform.m.emissiveFactor;

//     lightSample.pos      = position;
//     lightSample.normal   = normal;
//     lightSample.emission = emission;

//     float area      = length(cross(posWS0 - posWS1, posWS2 - posWS1)) * 0.5f;
//     lightSample.pdf = (1.f / area) * (1.f / instance.face_num);
// }

// LightSample PresampleLight(in Light light, in vec2 xi) {
//     LightSample lightSample;
//     switch (light.type) {
//         case EArea:
//             PresampleLightMesh(light, xi, lightSample);
//             break;
//         case EDirectional: {
//             lightSample.emission = light.radiance;
//             lightSample.pos      = normalize(-light.dir) * MAX_FLOAT;
//             lightSample.normal   = normalize(light.dir);
//             lightSample.pdf      = 1.f;
//         } break;
//     }
//     return lightSample;
// }
#endif