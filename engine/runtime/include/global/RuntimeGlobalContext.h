#pragma once

#include <memory>
#include <string>

#include <AlphaRay/SurfaceInfo.h>
#include <AlphaRay/RenderInterfaces.h>

namespace AlphaRay {
    class RenderContext;
}

namespace Bee {
    class ConfigManager;
    class RenderSystem;
    class BeeIO;
    class SceneContext;
    class RuntimeGlobalContext {
    public:
        RuntimeGlobalContext() = default;
        ~RuntimeGlobalContext() {};
        void InitializeSystem(const std::string& config_path);
        void InitializeSystemWithExternalRHI(const std::string& config_path, const ExternalRHIHandles& handles);
        void SetRenderInterfaces(std::shared_ptr<AlphaRay::IRenderSurfaceProvider> surface,
                                 std::shared_ptr<AlphaRay::IInputEventSink>        sink);
        void SetSurfaceInfo(const SurfaceInfo& info);
        const SurfaceInfo& GetSurfaceInfo() const { return m_surfaceInfo; }
        void SetInputCapturedByUI(bool captured);
        bool IsInputCapturedByUI() const { return m_inputCapturedByUI; }
        std::shared_ptr<AlphaRay::IRenderSurfaceProvider> GetSurfaceProvider() const { return m_surfaceProvider; }
        std::shared_ptr<AlphaRay::IInputEventSink>        GetInputSink() const { return m_inputSink; }

        std::shared_ptr<ConfigManager>           m_config_manager;
        std::shared_ptr<RenderSystem>            m_renderSystem;
        std::shared_ptr<BeeIO>                   io;
        std::shared_ptr<AlphaRay::RenderContext> m_renderContext;

        std::shared_ptr<AlphaRay::IRenderSurfaceProvider> m_surfaceProvider;
        std::shared_ptr<AlphaRay::IInputEventSink>        m_inputSink;

    private:
        void InitializeSystemInternal(const std::string& config_path, const ExternalRHIHandles* handles);
        SurfaceInfo m_surfaceInfo{1920, 1080, "AlphaRay", false};
        bool        m_inputCapturedByUI{false};
    };

    extern RuntimeGlobalContext g_runtime_global_context;
}// namespace Bee
