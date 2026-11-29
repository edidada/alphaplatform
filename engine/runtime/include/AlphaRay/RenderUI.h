#pragma once
#include <memory>
#include <functional>

class QWidget;

namespace AlphaRay {
    class AlphaRayRenderWidget;
    class RenderContext;
    //PIMPL
    class RenderUI{
    public:
        RenderUI();
        ~RenderUI();

        RenderUI(const RenderUI&) = delete;
        RenderUI& operator=(const RenderUI&) = delete;
        RenderUI(RenderUI&&) noexcept = default;
        RenderUI& operator=(RenderUI&&) noexcept = default;

        // Public interface to initialize the render UI
        void PrepareRenderSurface();
        void Initialize(RenderContext* context);
        void SetCustomPanelWidgetFactory(std::function<QWidget*(QWidget* parent)> factory);
        void StartFrameLoop(std::function<void()> frameCallback);
        int  Exec();
        AlphaRayRenderWidget* GetRenderWidget() const;

        private: 
        class RenderUIImpl; // Forward declaration of the implementation class

        std::unique_ptr<RenderUIImpl> m_impl; // Pointer to the implementation class
    };
} // namespace AlphaRay
