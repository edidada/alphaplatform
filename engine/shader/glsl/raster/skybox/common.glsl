#ifndef RASTER_SKYBOX_COMMON
#define RASTER_SKYBOX_COMMON

#ifndef M_PIf
#define M_PIf 3.14159265358979323846f
#endif

#ifndef M_2PIf
#define M_2PIf 6.28318530717958647692f
#endif

#ifndef M_PI_2f
#define M_PI_2f 1.57079632679489661923f
#endif

#ifndef M_1_PIf
#define M_1_PIf 0.318309886183790671538f
#endif

#ifndef NUM_SAMPLES
#define NUM_SAMPLES 1024u
#endif

vec4 SRGBtoLINEAR(vec4 srgbIn) {
    vec3 bLess  = step(vec3(0.04045), srgbIn.xyz);
    vec3 linOut = mix(srgbIn.xyz / vec3(12.92), pow((srgbIn.xyz + vec3(0.055)) / vec3(1.055), vec3(2.4)), bLess);
    return vec4(linOut, srgbIn.w);
}

vec3 CubeCoordToWorld(ivec3 cubeCoord, vec2 cubemapSize) {
    vec2 texCoord = vec2(cubeCoord.xy) / cubemapSize;
    texCoord      = texCoord * 2.0 - 1.0;// -1..1
    switch (cubeCoord.z) {
        case 0: return vec3(1.0, -texCoord.yx);            // posx
        case 1: return vec3(-1.0, -texCoord.y, texCoord.x);//negx
        case 2: return vec3(texCoord.x, 1.0, texCoord.y);  // posy
        case 3: return vec3(texCoord.x, -1.0, -texCoord.y);//negy
        case 4: return vec3(texCoord.x, -texCoord.y, 1.0); // posz
        case 5: return vec3(-texCoord.xy, -1.0);           // negz
    }

    // case 0: return vec3(1.0, texCoord.y, -texCoord.x); // posx
    // case 1: return vec3(-1.0, texCoord.y, texCoord.x); //negx
    // case 2: return vec3(texCoord.x, -1.0, texCoord.y); // posy
    // case 3: return vec3(texCoord.x, 1.0, -texCoord.y); //negy
    // case 4: return vec3(texCoord.x, texCoord.y, 1.0);  // posz
    // case 5: return vec3(-texCoord.x, texCoord.y, -1.0);// negz

    // case 0: return vec3(1.0, -texCoord.yx);            // posx
    // case 1: return vec3(-1.0, -texCoord.y, texCoord.x);//negx
    // case 2: return vec3(texCoord.x, 1.0, texCoord.y);  // posy
    // case 3: return vec3(texCoord.x, -1.0, -texCoord.y);//negy
    // case 4: return vec3(texCoord.x, -texCoord.y, 1.0); // posz
    // case 5: return vec3(-texCoord.xy, -1.0);           // negz

    return vec3(0.0);
}

ivec3 TexCoordToCube(vec3 texCoord, vec2 cubemapSize) {
    vec3 abst = abs(texCoord);
    texCoord /= max(abst.z, max(abst.x, abst.y));

    float cubeFace;
    vec2  uvCoord;
    if (abst.x > abst.y && abst.x > abst.z) {
        // x major
        float negx = step(texCoord.x, 0.0);
        uvCoord    = mix(-texCoord.zy, vec2(texCoord.z, -texCoord.y), negx);
        cubeFace   = negx;
    } else if (abst.y > abst.z) {
        // y major
        float negy = step(texCoord.y, 0.0);
        uvCoord    = mix(texCoord.xz, vec2(texCoord.x, -texCoord.z), negy);
        cubeFace   = 2.0 + negy;
    } else {
        // z major
        float negz = step(texCoord.z, 0.0);
        uvCoord    = mix(vec2(texCoord.x, -texCoord.y), -texCoord.xy, negz);
        cubeFace   = 4.0 + negz;
    }
    uvCoord = (uvCoord + 1.0) * 0.5;// 0..1
    uvCoord = uvCoord * cubemapSize;
    uvCoord = clamp(uvCoord, vec2(0.0), cubemapSize - vec2(1.0));

    return ivec3(ivec2(uvCoord), int(cubeFace));
}

#endif