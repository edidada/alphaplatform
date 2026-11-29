#pragma once

#include <AlphaRay/InputEvents.h>

#include <functional>
#include <vector>

#include <vulkan/vulkan_core.h>

namespace AlphaRay {

    class IRenderSurfaceProvider {
    public:
        using ResizeCallback = std::function<void(uint32_t width, uint32_t height)>;

        virtual ~IRenderSurfaceProvider() = default;

        virtual std::vector<const char*> GetRequiredInstanceExtensions() const = 0;
        virtual VkSurfaceKHR             CreateSurface(VkInstance instance)   = 0;
        virtual VkExtent2D               CurrentFramebufferExtent() const     = 0;
        virtual void                     SetFramebufferResizeCallback(ResizeCallback cb) = 0;
    };

    class IInputEventSink {
    public:
        using KeyCallback        = std::function<void(const KeyEvent&)>;
        using MouseCallback      = std::function<void(const MouseButtonEvent&)>;
        using CursorPosCallback  = std::function<void(const CursorPosEvent&)>;
        using ScrollCallback     = std::function<void(const ScrollEvent&)>;
        using FocusCallback      = std::function<void(bool)>;

        virtual ~IInputEventSink() = default;

        virtual void SetKeyCallback(KeyCallback cb)               = 0;
        virtual void SetMouseButtonCallback(MouseCallback cb)     = 0;
        virtual void SetCursorPosCallback(CursorPosCallback cb)   = 0;
        virtual void SetScrollCallback(ScrollCallback cb)         = 0;
        virtual void SetFocusCallback(FocusCallback cb)           = 0;
    };

}// namespace AlphaRay
