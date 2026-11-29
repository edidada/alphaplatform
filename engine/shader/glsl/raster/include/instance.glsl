#ifndef RASTER_INSTANCE
#define RASTER_INSTANCE

#extension GL_EXT_shader_explicit_arithmetic_types_int64 : require

struct InstanceTransform {
    mat4 to_world;
    mat4 to_model;
};

struct InstanceUniform {
    uint64_t material_address;
};

#endif