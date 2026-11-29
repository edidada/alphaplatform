#pragma once

#include <string>
#include <memory>
#include <array>
#include <vector>
#include <cstdint>

#include "AlphaRay/CameraContext.h"
namespace AlphaRay {
    //PIMPL
    class RenderContext : public std::enable_shared_from_this<RenderContext> {
    public:
        enum class UpdateMode { Static = 0, Config = 1, Physic = 2, Training = 3 };

        struct TrainingStreamOptions {
            std::string              endpoint;
            size_t                   numEnvs{1};
            size_t                   frameWidth{0};
            std::vector<std::string> labels;
            bool                     autoPlaceInstances{true};
            float                    instanceSpacing{2.0f};
            std::array<float, 3>     instanceOrigin{0.f, 0.f, 0.f};
        };
        RenderContext();
        ~RenderContext();

        RenderContext(const RenderContext&)            = delete;
        RenderContext& operator=(const RenderContext&) = delete;
        RenderContext(RenderContext&&) noexcept;
        RenderContext& operator=(RenderContext&&) noexcept;

        //Public interface to initialize the render contex t with a configuration file
        void Initialize(const std::string& config_path);
        void Release();
        //
        void drawFrame();
        void updateUserAction();
        void exitSync();
        //
        // Unified per-frame update by current mode
        void updateScene();
        // Unified mode control and physic-frame input
        void setUpdateMode(UpdateMode mode);
        void setPhysicFrames(const std::vector<std::vector<float>>& data);
        // Provide config file for Config mode
        void setConfigFile(const std::string& config_path);
        void setConfigFiles(const std::vector<std::string>& config_paths);
        void setConfigPlaybackFPS(float fps);
        void setTrainingStream(const TrainingStreamOptions& options);
        void setGroupVisibility(const std::vector<int>& visible_groups);
        void setSceneInstances(const std::vector<std::array<float, 3>>& offsets);
        void setSceneInstanceYaws(const std::vector<float>& yaws_deg);
        void setSceneInstancesGrid(size_t rows, size_t cols, float dx, float dy, std::array<float, 3> origin = {0.f, 0.f, 0.f});
        void setSceneInstancesAuto(size_t num, float spacing, std::array<float, 3> origin = {0.f, 0.f, 0.f});
        void setSingleInstanceGroup(uint32_t instance_id, uint32_t group_id);
        bool IsInstanceVisible(uint32_t instance_id);
        bool IsInstanceOpaque(uint32_t instance_id);

    private:
        class RenderContextImpl;

        std::unique_ptr<RenderContextImpl> m_impl;
    };

}// namespace AlphaRay
