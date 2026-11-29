#pragma once

#include <AlphaRay/RenderInterfaces.h>
#include <AlphaRay/SurfaceInfo.h>

#include <QWidget>

#include <memory>
#include <unordered_set>
#include <functional>
#include <vector>

class QWindow;
class QEvent;
class QMouseEvent;
class QWheelEvent;
class QKeyEvent;
class QTimer;

namespace AlphaRay {
    class RenderContext;

    class AlphaRayRenderWidget : public QWidget,
                                 public IRenderSurfaceProvider,
                                 public IInputEventSink {
    public:
        explicit AlphaRayRenderWidget(QWidget* parent = nullptr);
        ~AlphaRayRenderWidget() override;

        // IRenderSurfaceProvider
        std::vector<const char*> GetRequiredInstanceExtensions() const override;
        VkSurfaceKHR             CreateSurface(VkInstance instance) override;
        VkExtent2D               CurrentFramebufferExtent() const override;
        void                     SetFramebufferResizeCallback(ResizeCallback cb) override;
        bool                     EnsureExternalInstance();
        const Bee::ExternalRHIHandles& ExternalRHIHandles() const { return m_external_handles; }
        void                     SetRenderContext(RenderContext* ctx);
        void                     StartFrameLoop(std::function<void()> callback = {});
        void                     StopFrameLoop();
        bool                     AttachToRuntimeContext();
        bool                     IsSwapchainReady() const { return m_swapchain_ready; }
        void                     ForceFramebufferResync();

        // IInputEventSink
        void SetKeyCallback(KeyCallback cb) override;
        void SetMouseButtonCallback(MouseCallback cb) override;
        void SetCursorPosCallback(CursorPosCallback cb) override;
        void SetScrollCallback(ScrollCallback cb) override;
        void SetFocusCallback(FocusCallback cb) override;

        QWindow* renderWindow() const { return m_render_window; }

    protected:
        bool eventFilter(QObject* watched, QEvent* event) override;
        void focusInEvent(QFocusEvent* event) override;
        void focusOutEvent(QFocusEvent* event) override;
        void resizeEvent(QResizeEvent* event) override;
        void showEvent(QShowEvent* event) override;

    private:
        void initializeWindow();
        void updateFramebufferExtent(bool notify);
        void dispatchKeyEvent(QKeyEvent* event, InputAction action);
        void dispatchMouseButtonEvent(QMouseEvent* event, InputAction action);
        void dispatchMouseMoveEvent(QMouseEvent* event);
        void dispatchScrollEvent(QWheelEvent* event);
        void notifyFocus(bool focused);
        KeyCode     toKeyCode(int qt_key) const;
        MouseButton toMouseButton(Qt::MouseButton button) const;
        KeyModifier toKeyModifier(Qt::KeyboardModifiers mods) const;
        void        handleFrameTick();
        bool        createExternalDevice();

    private:
        QWindow*      m_render_window{nullptr};
        QWidget*      m_container{nullptr};
        VkExtent2D    m_framebuffer_extent{0, 0};
        ResizeCallback m_resize_callback;
        KeyCallback    m_key_callback;
        MouseCallback  m_mouse_callback;
        CursorPosCallback m_cursor_callback;
        ScrollCallback m_scroll_callback;
        FocusCallback  m_focus_callback;
        RenderContext*             m_render_context{nullptr};
        QTimer*                    m_frame_timer{nullptr};
        std::function<void()>      m_frame_callback;
        Bee::ExternalRHIHandles m_external_handles;
        bool                     m_external_instance_owned{false};
        bool                     m_external_device_owned{false};
        bool                     m_registered_with_runtime{false};
        bool                     m_swapchain_ready{false};
    };

}// namespace AlphaRay
