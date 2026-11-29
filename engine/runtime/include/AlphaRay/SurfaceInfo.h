#pragma once

#include <vulkan/vulkan_core.h>

namespace Bee {

    struct SurfaceInfo {
        int         width{1920};
        int         height{1080};
        const char* title{"AlphaRay"};
        bool        bFullScreen{false};
    };

    struct ExternalRHIHandles {
        VkInstance       instance{VK_NULL_HANDLE};
        VkPhysicalDevice physicalDevice{VK_NULL_HANDLE};
        VkDevice         device{VK_NULL_HANDLE};
        VkQueue          graphicsQueue{VK_NULL_HANDLE};
        VkQueue          presentQueue{VK_NULL_HANDLE};
        VkQueue          computeQueue{VK_NULL_HANDLE};
        uint32_t         graphicsQueueFamily{VK_QUEUE_FAMILY_IGNORED};
        uint32_t         presentQueueFamily{VK_QUEUE_FAMILY_IGNORED};
        uint32_t         computeQueueFamily{VK_QUEUE_FAMILY_IGNORED};
    };

}// namespace Bee
