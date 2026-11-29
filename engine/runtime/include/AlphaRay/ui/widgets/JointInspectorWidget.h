#pragma once

#include <cstddef>
#include <vector>

#include <AlphaRay/ui/JointUIState.h>

#include <QWidget>
class QCheckBox;
class QLabel;
class QSlider;
class QVBoxLayout;
class QTimer;

namespace AlphaRay {

class JointInspectorWidget : public QWidget {
public:
    explicit JointInspectorWidget(JointUIState* state, QWidget* parent = nullptr);
    ~JointInspectorWidget() override;

private:
    struct DofControl {
        size_t   index{0};
        QSlider* slider{nullptr};
        QLabel*  value_label{nullptr};
        float    min{0.0f};
        float    max{0.0f};
    };

    void refreshUI();
    bool needsRebuild(const std::vector<JointInfo>& joints);
    void rebuildControls(const std::vector<JointInfo>& joints);

private:
    JointUIState*           m_state{nullptr};
    QCheckBox*              m_pause_checkbox{nullptr};
    QLabel*                 m_dof_label{nullptr};
    QWidget*                m_controls_widget{nullptr};
    QVBoxLayout*            m_controls_layout{nullptr};
    QTimer*                 m_refresh_timer{nullptr};
    std::vector<DofControl> m_controls;
    std::vector<size_t>     m_signature;
};

} // namespace AlphaRay
