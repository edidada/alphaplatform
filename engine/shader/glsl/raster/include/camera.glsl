#ifndef RASTER_CAMERA
#define RASTER_CAMERA

struct GlobalCamera {
    mat4  view;        // world to view
    mat4  proj;        // view to clip
    mat4  clip_to_view;// clip to view
    mat4  pre_vp;      // previous world to clip
    mat4  inv_vp;      // inverse vp
    vec3  camera_pos;  // camera world position
    float far_plane;   // camera clip far plane
};

// struct IBLCameraInfo {
//     mat4  inv_vp;
//     vec3  camera_pos;
//     float padding0;
// };

// struct LightingCameraInfo {
//     mat4  inv_vp;
//     vec3  camera_pos;
//     float far_plane;
// };

#endif