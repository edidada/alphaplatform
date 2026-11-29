#pragma once

#include <cstdint>
#include <filesystem>
#include <string>

namespace Bee {
    enum class ERenderMethod : int {
        Path = 0,
        ReSTIR
    };
    enum class EGIRenderMethod : int {
        Path = 0,
        // Surfel
    };
    enum class ESceneType : int {
        UNKNOWN,
        MITSUBA,
        MJCF,
        URDF
    };

    class ConfigManager {
    public:
        void initialize(const std::filesystem::path&);
        void reset();

        std::string getWindowIconPath() const;
        std::string getWindowIconPathSmall() const;
        std::string getRootDir() const;
        std::string getShaderRootPath() const;

        std::filesystem::path getWorkspacePath() const;
        std::filesystem::path getSceneFilePath() const;
        // std::filesystem::path getEnvmapFilePath() const;
        std::filesystem::path getCubemapFilePath() const;
        ESceneType            getSceneType() const;
        std::filesystem::path getResourceRoot() const;
        std::filesystem::path getAssetRoot() const;

        int             debug_type  = 0;
        bool            accumulated = true;
        ERenderMethod   render_method;
        EGIRenderMethod gi_method = EGIRenderMethod::Path;

        uint32_t debug_mode            = 0;
        float    light_intensity_scale = 1.f;
        float    min_depth_bias        = 0.00075f;
        float    max_depth_bias        = 0.004f;
        float    ibl_scale_ratio       = 1.f;
        float    depth_vis_min         = 0.2f;
        float    depth_vis_max         = 10.0f;
        float    depth_vis_gamma       = 1.0f;
        bool     depth_vis_log_scale   = true;

        bool use_gamma_correction = true;
        bool use_tone_mapping     = true;
        bool use_di               = true;
        bool use_gi               = false;
        // bool use_denoise          = false;
        // bool use_brdf_ray         = true;

        // float neighbor_normal_threshold = 0.5f;
        // float neighbor_depth_threshold  = 0.1f;

    private:
        std::filesystem::path m_config_file;
        std::filesystem::path m_root_dir;
        std::filesystem::path m_workspace;
        std::filesystem::path m_scene_file;
        // std::filesystem::path m_envmap_file;
        std::filesystem::path m_cubemap_file;
        ESceneType            scenetype = ESceneType::UNKNOWN;

        void initializeFromConfigFile(const std::filesystem::path& config_path);
    };
}// namespace Bee
