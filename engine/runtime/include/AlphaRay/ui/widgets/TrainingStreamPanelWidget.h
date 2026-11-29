#pragma once

#include <cstddef>
#include <string>
#include <vector>

#include <QWidget>
namespace AlphaRay {

struct TrainingStreamPanelConfig {
    std::string              endpoint;
    size_t                   active_envs{0};
    size_t                   requested_envs{0};
    size_t                   frame_width{0};
    std::vector<std::string> labels;
};

class TrainingStreamPanelWidget : public QWidget {
public:
    TrainingStreamPanelWidget(const TrainingStreamPanelConfig& config, QWidget* parent = nullptr);
    ~TrainingStreamPanelWidget() override = default;

private:
    TrainingStreamPanelConfig m_config;
};

} // namespace AlphaRay
