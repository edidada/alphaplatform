#ifndef RASTER_SSGI_FUNCTION
#define RASTER_SSGI_FUNCTION

#extension GL_ARB_gpu_shader_int64 : require
#extension GL_ARB_shader_clock : require

#include "common.glsl"
#include "../include/random.glsl"
#include "../include/function.glsl"

void BuildONB(vec3 N, out vec3 b1, out vec3 b2) {
    float NzSign = abs(N.z) < Epsilon ? 1.f : sign(N.z);
    float a      = -1.f / (NzSign + N.z);
    float b      = N.x * N.y * a;
    b1           = vec3(1.f + NzSign * N.x * N.x * a, NzSign * b, -NzSign * N.x);
    b2           = vec3(b, NzSign + N.y * N.y * a, -N.y);
}

vec3 ToLocal(vec3 v, vec3 N, vec3 b1, vec3 b2) {
    return vec3(dot(v, b1), dot(v, b2), dot(v, N));
}

vec3 ToLocal(vec3 v, vec3 N) {
    vec3 b1;
    vec3 b2;
    BuildONB(N, b1, b2);
    return ToLocal(v, N, b1, b2);
}

vec3 ToWorld(vec3 v, vec3 N, vec3 b1, vec3 b2) {
    return b1 * v.x + b2 * v.y + N * v.z;
}

vec3 ToWorld(vec3 v, vec3 N) {
    vec3 b1;
    vec3 b2;
    BuildONB(N, b1, b2);
    return ToWorld(v, N, b1, b2);
}

float InterleavedGradientNoise(vec2 pos) {
    vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
    return fract(magic.z * fract(dot(pos, magic.xy)));
}

vec3 CosineSampleHemisphere(float u1, float u2) {
    vec3  p         = vec3(0.f);
    float sin_theta = sqrt(u1);
    float phi       = 2.0f * M_PIf * u2;
    p.x             = sin_theta * cos(phi);
    p.y             = sin_theta * sin(phi);
    p.z             = sqrt(max(0.f, 1.f - sin_theta * sin_theta));
    return p;
}

vec3 GetCosHemisphereSample(uint seed, vec3 hit_norm) {
    // Get local direction on hemisphere
    vec3 local_dir = CosineSampleHemisphere(rnd(seed), rnd(seed));

    // Get world reflection direction (ideal diffuse reflection)
    return ToWorld(local_dir, hit_norm);
}

vec3 GetCosHemisphereSample(float noise, vec3 hit_norm) {
    // Get local direction on hemisphere
    vec3 local_dir = CosineSampleHemisphere(noise, noise);

    // Get world reflection direction (ideal diffuse reflection)
    return ToWorld(local_dir, hit_norm);
}

vec4 GetStochasticNormal(vec3 world_normal) {
    // float noise = InterleavedGradientNoise(vec2(gl_GlobalInvocationID.xy)); // Animated Interleaved Gradint Noise
    // vec3 stochastic_normal = GetCosHemisphereSample(noise, world_normal);
    uint seed              = tea(gl_GlobalInvocationID.y * BlockSizeX + gl_GlobalInvocationID.x, int(clockARB()));
    vec3 stochastic_normal = GetCosHemisphereSample(seed, world_normal);

    return vec4(normalize(stochastic_normal), 0.f);
}

//FIXME: GBUFFER/RESULT Y-FLIP PROBLEM
vec3 Ndc2Pixel(vec3 ndc, vec2 resolution) {
    return (ndc * vec3(0.5f, 0.5f, 1.f) + vec3(0.5f, 0.5f, 0.f)) * vec3(resolution, 1.f);
}

SSGIRay World2Screen(SSGIRay ray, inout float tmax, uint width, uint height) {
    vec3 p0  = (camera.view * vec4(ray.origin, 1.f)).xyz;
    vec3 dir = normalize(camera.view * vec4(ray.dir, 0.f)).xyz;

    if (dir.z > 0.0) {
        tmax = min(tmax, abs(p0.z / dir.z) * 0.999);
    }

    vec3 p1      = p0 + tmax * dir;
    vec4 clip_p0 = camera.proj * vec4(p0, 1.f);
    vec4 clip_p1 = camera.proj * vec4(p1, 1.f);

    p0 = Ndc2Pixel(clip_p0.xyz / clip_p0.w, vec2(width, height));
    p1 = Ndc2Pixel(clip_p1.xyz / clip_p1.w, vec2(width, height));

    SSGIRay ssray;
    ssray.origin = p0;
    dir          = p1 - p0;
    float len    = length(dir.xy);
    ssray.dir    = dir / len;
    ssray.tmax   = len;
    return ssray;
}

bool HzbHit(vec3 p, int level) {
    vec2  uv    = p.xy / vec2(ssgi.screen_size);
    float depth = textureLod(hzb, uv, level).x;
    return p.z - Epsilon > depth;
}

bool SSGITrace(const in SSGIRay record, inout vec2 hit_pixel, inout float hit_t, inout vec2 debug_ray_dir_pixel) {
    float   tmax   = 1000.f;
    SSGIRay ss_ray = World2Screen(
        record,
        tmax,
        ssgi.screen_size.x,
        ssgi.screen_size.y);

    // imageStore(debug_ray_dir_result, ivec2(gl_GlobalInvocationID.xy), vec4(ss_ray.origin, ss_ray.tmax));
    // imageStore(debug_ray_dir_uv_result, ivec2(gl_GlobalInvocationID.xy), vec4(ss_ray.dir * ss_ray.tmax, 1.f));

    if (dot(ss_ray.dir, ss_ray.dir) < 1e-5) {
        return false;
    }

    debug_ray_dir_pixel = normalize(vec2(ss_ray.dir.xy));

    float march_step_base = 1.01;
    vec3  dir             = normalize(ss_ray.dir);
    float t               = 1.001;

    int level = 0;

    int accum_level0_steps = 0;

    while (t < ss_ray.tmax) {
        float march_step = march_step_base;
        for (int i = 0; i < level; ++i) {
            march_step *= 1.6;
        }
        float next_t = t + march_step;

        vec3  p     = ss_ray.origin + ss_ray.dir * next_t;
        ivec2 pixel = ivec2(p.xy);
        bool  oob   = false;
        if (any(greaterThanEqual(pixel, ivec2(ssgi.screen_size))))
            oob = true;
        if (any(lessThan(pixel, ivec2(0))))
            oob = true;
        if (next_t > ss_ray.tmax || oob) {
            if (level == 0)
                break;
            level--;
            continue;
        }
        if (HzbHit(p, level)) {
            if (level == 0) {
                hit_t     = next_t;
                hit_pixel = p.xy;
                return true;
            }
            level--;
            continue;
        } else {
            t = next_t;
        }
        if (level == 0) {
            accum_level0_steps++;
        } else {
            accum_level0_steps = 0;
        }
        if (level == 0) {
            if (accum_level0_steps >= 8) {
                level = min(level + 1, ssgi.max_mip_level);
            }
        } else {
            level = min(level + 1, ssgi.max_mip_level);
        }
    }
    return false;
}

#endif