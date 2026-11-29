#pragma once

#include <string>
#include <memory>
#include <vector>

#include "RenderContext.h"

using Vector3f   = std::array<float, 3>;
using Matrix4x4f = std::array<std::array<float, 4>, 4>;

namespace AlphaRay {
    using Vector3f = std::array<float, 3>;
    class CameraContext {
    public:
        ~CameraContext();//必须前向声明
    public:
        static std::shared_ptr<CameraContext> createCameraContext();
        static std::shared_ptr<CameraContext> getContext() { return context; }
        CameraContext(const CameraContext&) noexcept = delete;

        void Initialize();
        //bool create(type)
        bool       setFOV(float fov);
        bool       setNearFar(float near, float far);
        bool       move(Vector3f position);
        bool       rotate(float yaw, float pitch);
        bool       follow(uint32_t target);
        bool       setHeadlight(bool enable, float diffuse_color_intensity);
        float      getHeadlightIntensity();
        // Keep headlight radiance/active, only refresh direction from current camera
        bool       updateHeadlightDirection();
        Matrix4x4f getViewMatrix();
        Matrix4x4f getProjectionMatrix();
        //void depthBuffer()
    private:
        CameraContext();
        class CameraContextImpl;
        static std::shared_ptr<CameraContext> context;
        std::unique_ptr<CameraContextImpl>    m_impl;
    };

}// namespace AlphaRay
