#pragma once

#include <atomic>
#include <mutex>
#include <string>
#include <vector>

namespace AlphaRay {

struct JointInfo {
    std::string name;
    size_t      joint_index{0};
    size_t      dof_offset{0};
    size_t      dof_count{0};
    float       range_min{-3.1415926f};
    float       range_max{3.1415926f};
};

struct JointUIState {
    std::mutex             m;
    std::vector<JointInfo> joints;
    std::vector<float>     latest_positions;
    std::vector<float>     manual_positions;
    std::atomic<bool>      paused{false};
    std::atomic<bool>      apply_request{false};

    void syncManualFromLatest() {
        std::lock_guard<std::mutex> lock(m);
        manual_positions = latest_positions;
    }
};

} // namespace AlphaRay

