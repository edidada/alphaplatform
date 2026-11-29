#ifndef RASTER_COMMON
#define RASTER_COMMON

#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable
#extension GL_EXT_shader_explicit_arithmetic_types_int64 : require

#ifndef M_PIf
#define M_PIf 3.14159265358979323846f
#endif
#ifndef M_PI_2f
#define M_PI_2f 1.57079632679489661923f
#endif
#ifndef M_1_PIf
#define M_1_PIf 0.318309886183790671538f
#endif

#define DEBUG_MODE_NONE            0
#define DEBUG_MODE_DEPTH           1
#define DEBUG_MODE_BASECOLOR       2
#define DEBUG_MODE_NORMAL          3
#define DEBUG_MODE_METALLIC        4
#define DEBUG_MODE_ROUGHNESS       5
#define DEBUG_MODE_EMMISIVE        6
#define DEBUG_MODE_RESULT_DIFFUSE  7
#define DEBUG_MODE_RESULT_SPECULAR 8
#define DEBUG_MODE_RGB             9
#define DEBUG_MODE_SEGMENTATION    10

#define GBUFFER_ACCESS_FLAG_READ  (1)
#define GBUFFER_ACCESS_FLAG_WRITE (1 << 1)

#define FLAG_BIT_OFFSET_GAMMA_CORRECTION  (0)
#define FLAG_BIT_OFFSET_ACES_TONE_MAPPING (1)

const float Epsilon     = 0.00001;
const float MAX_FLOAT   = 1e16;
const vec3  Fdielectric = vec3(0.04);

const uint MAX_CASCADES = 4;

#endif
