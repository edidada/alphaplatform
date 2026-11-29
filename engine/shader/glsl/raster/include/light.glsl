#ifndef RASTER_LIGHT
#define RASTER_LIGHT

#define DIRECTIONAL_LIGHT 1
#define POINT_LIGHT       2
#define SPOT_LIGHT        3

struct Light {
    // color.w represents light intensity
    vec4 color;
    // position.w represents type of light
    vec4 position;
    vec4 direction;
    // (only used for spot lights) info.x represents light inner cone angle, info.y represents light outer cone angle
    vec4 info;
};

struct RasterPointLight {
    vec3  position;
    float radius;
    vec3  radiance;
    float padding;
};

struct RasterDirLight {
    vec3  direction;
    float padding1;
    vec3  radiance;
    float padding2;
};

struct RasterSpotLight {
    vec3  position;
    float falloffRadius; 

    vec3  direction;
    float coneAngleRadian;

    vec3  radiance;
    float penumbraAngleRadian;  
};


vec3 ApplyDirectionalLight(Light light, vec3 normal) {
    vec3 world_to_light = -light.direction.xyz;
    world_to_light      = normalize(world_to_light);
    float ndotl         = clamp(dot(normal, world_to_light), 0.0, 1.0);
    return ndotl * light.color.w * light.color.rgb;
}

vec3 ApplyPointLight(Light light, vec3 pos, vec3 normal) {

    vec3  world_to_light = light.position.xyz - pos;
    float dist           = length(world_to_light) * 0.005f;
    float atten          = 1.0 / (dist * dist);
    world_to_light       = normalize(world_to_light);
    float ndotl          = clamp((dot(normal, world_to_light)), 0.0, 1.0);
    return ndotl * light.color.w * atten * light.color.rgb;
}

vec3 ApplySpotLight(Light light, vec3 pos, vec3 normal) {
    vec3  light_to_pixel   = normalize(pos - light.position.xyz);
    float theta            = dot(light_to_pixel, normalize(light.direction.xyz));
    float inner_cone_angle = light.info.x;
    float outer_cone_angle = light.info.y;
    float intensity        = (theta - outer_cone_angle) / (inner_cone_angle - outer_cone_angle);
    return intensity * light.color.w * light.color.rgb;
}

vec3 ApplyLight(Light light, vec3 pos, vec3 normal) {
    if (light.direction.w == DIRECTIONAL_LIGHT) {
        return ApplyDirectionalLight(light, normal);
    } else if (light.direction.w == POINT_LIGHT) {
        return ApplyPointLight(light, pos, normal);
    } else if (light.direction.w == SPOT_LIGHT) {
        return ApplySpotLight(light, pos, normal);
    }
    return vec3(0, 0, 0);
}

#endif