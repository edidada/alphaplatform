#include <AlphaRay/RenderContext.h>
#include <AlphaRay/CameraContext.h>
#include <AlphaRay/ui/AlphaRayRenderWidget.h>
#include <AlphaRay/ui/JointUIState.h>
#include <AlphaRay/ui/widgets/JointInspectorWidget.h>
#include <AlphaRay/ui/widgets/TrainingStreamPanelWidget.h>
#include "global/RuntimeGlobalContext.h"
#include "core/config/ConfigManager.h"

#include <QApplication>
#include <QCheckBox>
#include <QComboBox>
#include <QCoreApplication>
#include <QDockWidget>
#include <QDir>
#include <QDoubleSpinBox>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFileDialog>
#include <QFileInfo>
#include <QGuiApplication>
#include <QFormLayout>
#include <QFrame>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QMainWindow>
#include <QStringList>
#include <QMessageBox>
#include <QPlainTextEdit>
#include <QSignalBlocker>
#include <QPushButton>
#include <QScrollArea>
#include <QSpinBox>
#include <QTextStream>
#include <QTimer>
#include <QVBoxLayout>
#include <QWidget>
#include <QScreen>
#include <QTemporaryFile>
#include <QFile>

#include <algorithm>
#include <atomic>
#include <array>
#include <chrono>
#include <cstring>
#include <filesystem>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#include <cstdlib>
#include <cmath>

namespace Bee {
    class BeeView {
    public:
        static float sensitivity_scale;
    };
}

extern "C" {
#include <alphaphy_ffi.h>
}

#ifndef BEE_ROOT_DIR
#define BEE_ROOT_DIR "."
#endif

namespace UnifiedDemo {

using UpdateMode = AlphaRay::RenderContext::UpdateMode;

std::string resolvePath(const std::string& input) {
    std::filesystem::path p(input);
    if (p.is_absolute()) {
        return p.lexically_normal().string();
    }
    std::filesystem::path base = std::filesystem::path(BEE_ROOT_DIR).parent_path();
    return (base / p).lexically_normal().string();
}

void setUpAxisEnv(const std::string& axis) {
#if defined(_WIN32)
    _putenv_s("AR_UP_AXIS", axis.c_str());
#else
    setenv("AR_UP_AXIS", axis.c_str(), 1);
#endif
}

struct CommandLineOptions {
    std::string sceneConfig      = resolvePath("workspace/scenes/robots/bipedal_robots/g1/scene.xml");
    std::string kinematicsConfig;
    std::string alphaphyModel    = sceneConfig;
    std::string trainingEndpoint = "tcp://127.0.0.1:6006";
    size_t      trainingEnvs     = 1;
    size_t      trainingWidth    = 0;
    double      physicsHz        = 240.0;
    bool        hasModelOverride = false;
};

CommandLineOptions parseArgs(int argc, char** argv) {
    CommandLineOptions opts;
    for (int i = 1; i < argc; ++i) {
        std::string arg = argv[i];
        if (arg.rfind("--scene=", 0) == 0) {
            opts.sceneConfig = resolvePath(arg.substr(std::strlen("--scene=")));
            continue;
        }
        if (arg.rfind("--config=", 0) == 0) {
            opts.sceneConfig = resolvePath(arg.substr(std::strlen("--config=")));
            continue;
        }
        if (arg.rfind("--kinematics=", 0) == 0) {
            opts.kinematicsConfig = resolvePath(arg.substr(std::strlen("--kinematics=")));
            continue;
        }
        if (arg.rfind("--model=", 0) == 0) {
            opts.alphaphyModel = resolvePath(arg.substr(std::strlen("--model=")));
            opts.hasModelOverride = true;
            continue;
        }
        if (arg.rfind("--endpoint=", 0) == 0) {
            opts.trainingEndpoint = arg.substr(std::strlen("--endpoint="));
            continue;
        }
        if (arg.rfind("--num-envs=", 0) == 0) {
            opts.trainingEnvs = std::max<size_t>(1, std::stoul(arg.substr(std::strlen("--num-envs="))));
            continue;
        }
        if (arg.rfind("--frame-width=", 0) == 0) {
            opts.trainingWidth = std::stoul(arg.substr(std::strlen("--frame-width=")));
            continue;
        }
        if (arg.rfind("--physics-hz=", 0) == 0) {
            opts.physicsHz = std::max(1.0, std::stod(arg.substr(std::strlen("--physics-hz="))));
            continue;
        }
    }
    if (opts.alphaphyModel.empty()) {
        opts.alphaphyModel = opts.sceneConfig;
    }
    return opts;
}

enum class Mode { Scene = 0, Physic = 1, Training = 2 };

struct SharedFrames {
    std::mutex                      m;
    std::vector<std::vector<float>> frames;
    std::atomic<uint64_t>           seq{0};
    std::atomic<bool>               has_new{false};
    std::atomic<bool>               stop{false};
};

QLabel* createSectionLabel(const QString& text) {
    auto* label = new QLabel(text.toUpper());
    label->setObjectName(QStringLiteral("RenderUISectionLabel"));
    label->setSizePolicy(QSizePolicy::Preferred, QSizePolicy::Fixed);
    return label;
}

QFrame* createSeparator() {
    auto* line = new QFrame();
    line->setObjectName(QStringLiteral("RenderUISeparator"));
    line->setFrameShape(QFrame::NoFrame);
    line->setFixedHeight(1);
    return line;
}

QString demoStyleSheet(int fontPx,
                       int dockTitlePadding,
                       int panelRadius,
                       int controlRadius,
                       int buttonPadV,
                       int buttonPadH,
                       int fieldPadV,
                       int fieldPadH) {
    return QStringLiteral(
        "QWidget { color: #d7e0ff; background-color: #131722; font-family: \"Inter\", \"Segoe UI\", sans-serif; font-size: %1px; }\n"
        "QMainWindow { background-color: #0e121b; }\n"
        "QDockWidget { titlebar-close-icon: url(none); titlebar-normal-icon: url(none); }\n"
        "QDockWidget::title { background-color: #0e121b; padding: %2px; color: #c4d0ff; }\n"
        "#RenderUIPanel { background: #151a26; border-radius: %3px; }\n"
        "#RenderUICard { background: #101320; border: 1px solid #1e2535; border-radius: %3px; }\n"
        "#RenderUISectionLabel { font-weight: 600; letter-spacing: 0.08em; color: #9fb6ff; }\n"
        "#RenderUISeparator { background-color: #1f2635; }\n"
        "QPushButton { background-color: #2761ff; border: none; border-radius: %4px; padding: %5px %6px; color: white; font-weight: 600; }\n"
        "QPushButton:disabled { background-color: #1b2a4d; color: #7b88b6; }\n"
        "QLineEdit, QSpinBox, QDoubleSpinBox, QComboBox, QPlainTextEdit { background-color: #0b0f19; border: 1px solid #1f2636; border-radius: %4px; padding: %7px %8px; color: #dce4ff; }\n"
        "QLabel { color: #d7e0ff; }\n"
        "QScrollArea { background: transparent; }\n")
        .arg(fontPx)
        .arg(dockTitlePadding)
        .arg(panelRadius)
        .arg(controlRadius)
        .arg(buttonPadV)
        .arg(buttonPadH)
        .arg(fieldPadV)
        .arg(fieldPadH);
}

class AlphaRayDemoApp {
public:
    AlphaRayDemoApp(int& argc, char** argv, const CommandLineOptions& defaults)
        : m_app(argc, argv)
        , m_defaults(defaults)
        , m_cliAlphaPhyModel(defaults.alphaphyModel)
        , m_hasModelOverride(defaults.hasModelOverride) {
        m_initialWorkingDir = QCoreApplication::applicationDirPath();
        if (!m_initialWorkingDir.isEmpty()) {
            QDir::setCurrent(m_initialWorkingDir);
        } else {
            m_initialWorkingDir = QDir::currentPath();
        }
        m_defaultRendererConfig = QString::fromStdString(resolvePath("configs/AlphaPlatform.ini"));
        if (!QFileInfo::exists(m_defaultRendererConfig)) {
            m_defaultRendererConfig = QString::fromStdString(resolvePath("configs/BeeEditorDebug.ini"));
        }
    }

    ~AlphaRayDemoApp() { shutdown(); }

    bool initialize() {
        computeUiScale();
        m_renderWidget = std::make_unique<AlphaRay::AlphaRayRenderWidget>();
        m_renderWidget->AttachToRuntimeContext();

        auto* central = new QWidget();
        auto* central_layout = new QVBoxLayout(central);
        central_layout->setContentsMargins(0, 0, 0, 0);
        central_layout->setSpacing(0);
        central_layout->addWidget(m_renderWidget.get(), 1);
        m_mainWindow.setCentralWidget(central);
        m_mainWindow.setWindowTitle(QStringLiteral("AlphaPlatform"));
        m_mainWindow.setStyleSheet(buildStyleSheet());
        m_mainWindow.setDockOptions(QMainWindow::AllowNestedDocks | QMainWindow::AllowTabbedDocks);

        buildDockWidgets();
        applyInitialOptions();
        if (!reloadCurrentMode()) {
            return false;
        }
        m_mainWindow.showMaximized();
        waitForSwapchainReady();
        startFrameLoop();
        return true;
    }

    int exec() {
        int code = m_app.exec();
        shutdown();
        return code;
    }

private:
    void computeUiScale() {
        double scale = 1.0;
        if (auto* screen = QGuiApplication::primaryScreen()) {
            const QRect geom = screen->availableGeometry();
            const double wScale = static_cast<double>(geom.width()) / 1920.0;
            const double hScale = static_cast<double>(geom.height()) / 1080.0;
            scale = std::clamp(std::min(wScale, hScale), 0.6, 1.0);
        }
        m_uiScale = scale;
    }

    int scalePx(double value) const { return static_cast<int>(std::round(value * m_uiScale)); }

    QString buildStyleSheet() const {
        return demoStyleSheet(scalePx(19),
                              scalePx(6),
                              scalePx(8),
                              scalePx(6),
                              scalePx(6),
                              scalePx(14),
                              scalePx(4),
                              scalePx(8));
    }

    QWidget* wrapDockContent(QWidget* content, bool disableHorizontal = false) {
        auto* scroll = new QScrollArea(&m_mainWindow);
        scroll->setWidget(content);
        scroll->setWidgetResizable(true);
        scroll->setFrameShape(QFrame::NoFrame);
        scroll->setHorizontalScrollBarPolicy(disableHorizontal ? Qt::ScrollBarAlwaysOff : Qt::ScrollBarAsNeeded);
        scroll->setVerticalScrollBarPolicy(Qt::ScrollBarAsNeeded);
        return scroll;
    }

    QString prepareRendererConfig(const QString& sceneFile) {
        if (sceneFile.isEmpty()) {
            return m_defaultRendererConfig;
        }
        QString resolvedScene = sceneFile;
        QFileInfo sceneInfo(sceneFile);
        if (!sceneInfo.isAbsolute()) {
            resolvedScene = QString::fromStdString(resolvePath(sceneFile.toStdString()));
            sceneInfo = QFileInfo(resolvedScene);
        } else {
            resolvedScene = sceneInfo.absoluteFilePath();
        }
        QString workspaceRoot = findWorkspaceRoot(resolvedScene);
        QFile baseConfig(m_defaultRendererConfig);
        if (!baseConfig.open(QIODevice::ReadOnly | QIODevice::Text)) {
            return m_defaultRendererConfig;
        }
        // Keep temp config under the same folder as template so ConfigManager's root_dir stays正确
        QFileInfo tplInfo(m_defaultRendererConfig);
        auto tempFile = std::make_unique<QTemporaryFile>(tplInfo.absolutePath() + "/alpharay_unified_demoXXXXXX.ini");
        tempFile->setAutoRemove(false);
        if (!tempFile->open()) {
            return m_defaultRendererConfig;
        }
        QTextStream in(&baseConfig);
        QTextStream out(tempFile.get());
        bool sceneWritten     = false;
        while (!in.atEnd()) {
            QString line = in.readLine();
            if (line.startsWith(QStringLiteral("scene="))) {
                QDir wsDir(workspaceRoot);
                QString relScene = wsDir.relativeFilePath(resolvedScene);
                if (relScene.isEmpty() || relScene.startsWith(QLatin1String("../"))) {
                    relScene = resolvedScene;
                }
                line = QStringLiteral("scene=%1").arg(relScene);
                sceneWritten = true;
            }
            out << line << '\n';
        }
        if (!sceneWritten) {
            out << QStringLiteral("scene=%1\n").arg(resolvedScene);
        }
        out.flush();
        tempFile->flush();
        QString configPath = tempFile->fileName();
        m_tempConfigFiles.clear();
        m_tempConfigFiles.emplace_back(std::move(tempFile));
        return configPath;
    }

    QString findWorkspaceRoot(const QString& sceneFile) const {
        QFileInfo info(sceneFile);
        QString resolved = sceneFile;
        if (!info.isAbsolute()) {
            resolved = QString::fromStdString(resolvePath(sceneFile.toStdString()));
            info = QFileInfo(resolved);
        }
        QDir dir = info.isDir() ? QDir(info.absoluteFilePath()) : info.dir();
        while (dir.exists()) {
            if (dir.dirName() == QStringLiteral("workspace")) {
                return dir.absolutePath();
            }
            if (!dir.cdUp()) {
                break;
            }
        }
        return QString::fromStdString(resolvePath("workspace"));
    }
    void buildDockWidgets() {
        m_infoDock = new QDockWidget(QStringLiteral("信息"), &m_mainWindow);
        m_infoDock->setAllowedAreas(Qt::LeftDockWidgetArea | Qt::RightDockWidgetArea);
        m_infoDock->setWidget(wrapDockContent(createInfoPanel()));
        m_mainWindow.addDockWidget(Qt::LeftDockWidgetArea, m_infoDock);

        m_cameraDock = new QDockWidget(QStringLiteral("相机"), &m_mainWindow);
        m_cameraDock->setAllowedAreas(Qt::LeftDockWidgetArea | Qt::RightDockWidgetArea);
        m_cameraDock->setWidget(wrapDockContent(createCameraPanel(), true));
        m_mainWindow.addDockWidget(Qt::RightDockWidgetArea, m_cameraDock);

        m_jointDock = new QDockWidget(QStringLiteral("关节面板"), &m_mainWindow);
        m_jointDock->setAllowedAreas(Qt::AllDockWidgetAreas);
        m_jointWidget = new AlphaRay::JointInspectorWidget(&m_jointState, m_jointDock);
        m_jointDock->setWidget(m_jointWidget);
        m_mainWindow.addDockWidget(Qt::RightDockWidgetArea, m_jointDock);

        m_trainingDock = new QDockWidget(QStringLiteral("训练"), &m_mainWindow);
        m_trainingDock->setAllowedAreas(Qt::AllDockWidgetAreas);
        showTrainingPanelMessage(QStringLiteral("训练流未启动"));
        m_mainWindow.splitDockWidget(m_cameraDock, m_trainingDock, Qt::Vertical);
    }

    QWidget* createInfoPanel() {
        const int margin        = scalePx(12);
        const int spacing       = scalePx(6);
        const int cardSpacing   = scalePx(8);
        const int labelWidth    = scalePx(80);
        const int pickerWidth   = scalePx(64);
        auto* widget = new QWidget();
        widget->setObjectName(QStringLiteral("RenderUIPanel"));
        auto* layout = new QVBoxLayout(widget);
        layout->setContentsMargins(margin, margin, margin, margin);
        layout->setSpacing(spacing);

        layout->addWidget(createSectionLabel(QStringLiteral("会话控制")));
        auto* control_card = new QFrame(widget);
        control_card->setObjectName(QStringLiteral("RenderUICard"));
        auto* control_layout = new QVBoxLayout(control_card);
        control_layout->setContentsMargins(margin, margin, margin, margin);
        control_layout->setSpacing(cardSpacing);
        layout->addWidget(control_card);

        auto makeRow = [&](const QString& label, QWidget* field) {
            auto* row = new QWidget(control_card);
            auto* h = new QHBoxLayout(row);
            h->setContentsMargins(0, 0, 0, 0);
            h->setSpacing(spacing);
            auto* text = new QLabel(label, row);
            text->setMinimumWidth(labelWidth);
            h->addWidget(text);
            h->addWidget(field, 1);
            control_layout->addWidget(row);
        };

        m_modeCombo = new QComboBox(control_card);
        m_modeCombo->addItem(QStringLiteral("场景"), QVariant::fromValue(static_cast<int>(Mode::Scene)));
        m_modeCombo->addItem(QStringLiteral("物理"), QVariant::fromValue(static_cast<int>(Mode::Physic)));
        m_modeCombo->addItem(QStringLiteral("训练"), QVariant::fromValue(static_cast<int>(Mode::Training)));
        QObject::connect(m_modeCombo,
                         QOverload<int>::of(&QComboBox::currentIndexChanged),
                         control_card,
                         [this](int) { updateControlStates(); });
        makeRow(QStringLiteral("模式"), m_modeCombo);

        auto makePathRow = [&](const QString& label, QLineEdit*& line, bool file) {
            auto* container = new QWidget(control_card);
            auto* h = new QHBoxLayout(container);
            h->setContentsMargins(0, 0, 0, 0);
            h->setSpacing(spacing);
            line = new QLineEdit(container);
            line->setPlaceholderText(label);
            line->setToolTip(label);
            h->addWidget(line, 1);
            auto* button = new QPushButton(QStringLiteral("选择"), container);
            button->setMinimumWidth(pickerWidth);
            button->setToolTip(label);
            QObject::connect(button, &QPushButton::clicked, container, [this, line, file]() {
                browsePath(line, file);
            });
            h->addWidget(button);
            QObject::connect(line, &QLineEdit::textChanged, container, [this](const QString&) {
                validateInputs();
            });
            makeRow(label, container);
        };

        makePathRow(QStringLiteral("场景文件"), m_scenePathEdit, true);
        makePathRow(QStringLiteral("运动配置"), m_kinematicsPathEdit, true);

        auto makeSpinRow = [&](const QString& label, QWidget* spin) {
            makeRow(label, spin);
        };

        m_endpointEdit = new QLineEdit(control_card);
        makeRow(QStringLiteral("训练端点"), m_endpointEdit);
        QObject::connect(m_endpointEdit, &QLineEdit::textChanged, control_card, [this](const QString&) {
            updateControlStates();
        });
        m_endpointEdit->setEnabled(false);

        m_envSpin = new QSpinBox(control_card);
        m_envSpin->setRange(1, 1024);
        makeSpinRow(QStringLiteral("训练环境数"), m_envSpin);
        m_envSpin->setEnabled(false);

        m_frameWidthSpin = new QSpinBox(control_card);
        m_frameWidthSpin->setRange(0, 4096);
        makeSpinRow(QStringLiteral("帧宽度"), m_frameWidthSpin);
        m_frameWidthSpin->setEnabled(false);

        m_spacingSpin = new QDoubleSpinBox(control_card);
        m_spacingSpin->setRange(0.1, 100.0);
        m_spacingSpin->setDecimals(2);
        m_spacingSpin->setSingleStep(0.1);
        m_spacingSpin->setValue(2.0);
        makeSpinRow(QStringLiteral("环境间隔"), m_spacingSpin);
        m_spacingSpin->setEnabled(false);

        m_labelsEdit = new QLineEdit(control_card);
        m_labelsEdit->setPlaceholderText(QStringLiteral("切换可视化显卡结点(g1:0)"));
        makeRow(QStringLiteral("订阅标签"), m_labelsEdit);
        m_labelsEdit->setEnabled(false);

        m_physicsHzSpin = new QDoubleSpinBox(control_card);
        m_physicsHzSpin->setRange(1.0, 2000.0);
        m_physicsHzSpin->setDecimals(1);
        m_physicsHzSpin->setSingleStep(10.0);
        makeSpinRow(QStringLiteral("物理频率 Hz"), m_physicsHzSpin);

        m_startButton = new QPushButton(QStringLiteral("开始仿真"), control_card);
        QObject::connect(m_startButton, &QPushButton::clicked, control_card, [this]() { reloadCurrentMode(); });
        control_layout->addWidget(m_startButton);
        m_warningLabel = new QLabel(control_card);
        m_warningLabel->setObjectName(QStringLiteral("RenderUIWarningLabel"));
        m_warningLabel->setStyleSheet(QStringLiteral("color: #ff8080;"));
        m_warningLabel->setWordWrap(true);
        m_warningLabel->setVisible(false);
        control_layout->addWidget(m_warningLabel);

        layout->addWidget(createSeparator());

        layout->addWidget(createSectionLabel(QStringLiteral("性能")));
        m_fpsLabel = new QLabel(QStringLiteral("帧率：-- FPS"), widget);
        layout->addWidget(m_fpsLabel);
        layout->addWidget(createSeparator());

        layout->addWidget(createSectionLabel(QStringLiteral("相机与光照")));
        auto* tuning_card = new QFrame(widget);
        tuning_card->setObjectName(QStringLiteral("RenderUICard"));
        auto* tuning_layout = new QVBoxLayout(tuning_card);
        tuning_layout->setContentsMargins(margin, margin, margin, margin);
        tuning_layout->setSpacing(cardSpacing);
        layout->addWidget(tuning_card);

        auto* tuning_form = new QFormLayout();
        tuning_form->setLabelAlignment(Qt::AlignLeft);
        tuning_form->setHorizontalSpacing(scalePx(16));
        tuning_form->setVerticalSpacing(spacing);
        tuning_layout->addLayout(tuning_form);

        auto* sensitivity = new QDoubleSpinBox(widget);
        sensitivity->setRange(0.01, 100.0);
        sensitivity->setDecimals(2);
        sensitivity->setSingleStep(0.1);
        sensitivity->setValue(Bee::BeeView::sensitivity_scale);
        QObject::connect(sensitivity,
                         qOverload<double>(&QDoubleSpinBox::valueChanged),
                         widget,
                         [](double value) {
                             Bee::BeeView::sensitivity_scale = std::clamp(static_cast<float>(value), 0.01f, 100.f);
                         });
        tuning_form->addRow(QStringLiteral("相机灵敏度"), sensitivity);

        auto add_spin = [&](const QString& label, double min, double max, double step, QDoubleSpinBox*& handle, auto setter) {
            handle = new QDoubleSpinBox(widget);
            handle->setRange(min, max);
            handle->setDecimals(4);
            handle->setSingleStep(step);
            handle->setEnabled(false);
            QObject::connect(
                handle,
                qOverload<double>(&QDoubleSpinBox::valueChanged),
                widget,
                [this, setter](double v) {
                    if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                        setter(*config, static_cast<float>(v));
                    }
                });
            tuning_form->addRow(label, handle);
        };

        add_spin(QStringLiteral("光照强度（倍数）"),
                 0.001,
                 4.0,
                 0.01,
                 m_lightScaleSpin,
                 [](Bee::ConfigManager& cfg, float v) { cfg.light_intensity_scale = v; });
        add_spin(QStringLiteral("最小深度偏移"),
                 0.0,
                 1.0,
                 0.0001,
                 m_minBiasSpin,
                 [](Bee::ConfigManager& cfg, float v) { cfg.min_depth_bias = v; });
        add_spin(QStringLiteral("最大深度偏移"),
                 0.0,
                 1.0,
                 0.0001,
                 m_maxBiasSpin,
                 [](Bee::ConfigManager& cfg, float v) { cfg.max_depth_bias = v; });
        add_spin(QStringLiteral("IBL 亮度（倍数）"),
                 0.2,
                 2.0,
                 0.05,
                 m_iblScaleSpin,
                 [](Bee::ConfigManager& cfg, float v) { cfg.ibl_scale_ratio = v; });

        auto add_flag = [&](const QString& label, QCheckBox*& handle, auto setter) {
            handle = new QCheckBox(label, tuning_card);
            handle->setEnabled(false);
            QObject::connect(handle, &QCheckBox::toggled, widget, [setter](bool checked) {
                if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                    setter(*config, checked);
                }
            });
            tuning_layout->addWidget(handle);
        };
        add_flag(QStringLiteral("伽马校正"), m_gammaCheck, [](Bee::ConfigManager& cfg, bool b) { cfg.use_gamma_correction = b; });
        add_flag(QStringLiteral("色调映射"), m_toneCheck, [](Bee::ConfigManager& cfg, bool b) { cfg.use_tone_mapping = b; });
        add_flag(QStringLiteral("累计渲染"), m_accumCheck, [](Bee::ConfigManager& cfg, bool b) { cfg.accumulated = b; });

        layout->addWidget(createSeparator());
        layout->addWidget(createSectionLabel(QStringLiteral("通用调试")));
        auto* debug_group = new QGroupBox(widget);
        debug_group->setObjectName(QStringLiteral("RenderUICard"));
        auto* debug_layout = new QVBoxLayout(debug_group);
        debug_layout->setContentsMargins(margin, margin, margin, margin);
        debug_layout->setSpacing(cardSpacing);

        m_debugCombo = new QComboBox(debug_group);
        QStringList debug_modes = {
            QStringLiteral("无"),        QStringLiteral("深度"),     QStringLiteral("底色"),
            QStringLiteral("法线"),      QStringLiteral("金属度"),   QStringLiteral("粗糙度"),
            QStringLiteral("自发光"),    QStringLiteral("漫反射"),   QStringLiteral("镜面"),
            QStringLiteral("RGB"),
            QStringLiteral("实例分割"),
        };
        m_debugCombo->addItems(debug_modes);
        m_debugCombo->setEnabled(false);
        QObject::connect(m_debugCombo,
                         qOverload<int>(&QComboBox::currentIndexChanged),
                         widget,
                         [](int index) {
                             if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                                 config->debug_mode = index;
                             }
                         });
        debug_layout->addWidget(m_debugCombo);

        auto add_depth_spin = [&](const QString& label,
                                  QDoubleSpinBox*& handle,
                                  double min_value,
                                  double max_value,
                                  double step,
                                  auto setter) {
            handle = new QDoubleSpinBox(debug_group);
            handle->setRange(min_value, max_value);
            handle->setDecimals(3);
            handle->setSingleStep(step);
            handle->setEnabled(false);
            QObject::connect(handle, qOverload<double>(&QDoubleSpinBox::valueChanged), widget, [setter](double value) {
                if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                    setter(*config, static_cast<float>(value));
                }
            });
            auto* row = new QWidget(debug_group);
            auto* row_layout = new QHBoxLayout(row);
            row_layout->setContentsMargins(0, 0, 0, 0);
            row_layout->setSpacing(scalePx(8));
            row_layout->addWidget(new QLabel(label, row));
            row_layout->addWidget(handle, 1);
            debug_layout->addWidget(row);
        };

        add_depth_spin(QStringLiteral("Depth min (m)"),
                       m_depthMinSpin,
                       0.0,
                       1e6,
                       0.05,
                       [](Bee::ConfigManager& cfg, float v) { cfg.depth_vis_min = v; });
        add_depth_spin(QStringLiteral("Depth max (m)"),
                       m_depthMaxSpin,
                       0.0,
                       1e6,
                       0.1,
                       [](Bee::ConfigManager& cfg, float v) { cfg.depth_vis_max = v; });
        add_depth_spin(QStringLiteral("Depth gamma"),
                       m_depthGammaSpin,
                       0.05,
                       5.0,
                       0.05,
                       [](Bee::ConfigManager& cfg, float v) { cfg.depth_vis_gamma = v; });

        m_depthLogCheck = new QCheckBox(QStringLiteral("Depth log scale"), debug_group);
        m_depthLogCheck->setEnabled(false);
        QObject::connect(m_depthLogCheck, &QCheckBox::toggled, widget, [](bool checked) {
            if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                config->depth_vis_log_scale = checked;
            }
        });
        debug_layout->addWidget(m_depthLogCheck);

        auto add_debug_flag = [&](const QString& label, QCheckBox*& handle, auto setter) {
            handle = new QCheckBox(label, debug_group);
            handle->setEnabled(false);
            QObject::connect(handle, &QCheckBox::toggled, widget, [setter](bool checked) {
                if (auto config = Bee::g_runtime_global_context.m_config_manager) {
                    setter(*config, checked);
                }
            });
            debug_layout->addWidget(handle);
        };
        add_debug_flag(QStringLiteral("显示直射光"), m_showDiCheck, [](Bee::ConfigManager& cfg, bool b) { cfg.use_di = b; });
        add_debug_flag(QStringLiteral("显示全局光"), m_showGiCheck, [](Bee::ConfigManager& cfg, bool b) { cfg.use_gi = b; });
        layout->addWidget(debug_group);

        layout->addStretch();
        return widget;
    }

    QWidget* createCameraPanel() {
        const int margin        = scalePx(12);
        const int spacing       = scalePx(6);
        const int cardSpacing   = scalePx(6);
        const int labelWidth    = scalePx(48);
        const int labelMaxWidth = scalePx(60);
        auto* widget = new QWidget();
        widget->setObjectName(QStringLiteral("RenderUIPanel"));
        auto* layout = new QVBoxLayout(widget);
        layout->setContentsMargins(margin, margin, margin, margin);
        layout->setSpacing(spacing);

        auto makeRowWidget = [spacing](std::initializer_list<QWidget*> widgets, QWidget* parent) {
            auto* container = new QWidget(parent);
            auto* rowLayout = new QHBoxLayout(container);
            rowLayout->setContentsMargins(0, 0, 0, 0);
            rowLayout->setSpacing(spacing);
            for (QWidget* w : widgets) {
                rowLayout->addWidget(w);
            }
            rowLayout->addStretch();
            return container;
        };

        layout->addWidget(createSectionLabel(QStringLiteral("相机控制")));
        auto* control_card = new QFrame(widget);
        control_card->setObjectName(QStringLiteral("RenderUICard"));
        auto* control_layout = new QVBoxLayout(control_card);
        control_layout->setContentsMargins(margin, margin, margin, margin);
        control_layout->setSpacing(cardSpacing);
        layout->addWidget(control_card);

        auto addControlRow = [&](const QString& label, QWidget* row_widget) {
            auto* row_container = new QWidget(control_card);
            auto* row_layout = new QHBoxLayout(row_container);
            row_layout->setContentsMargins(0, 0, 0, 0);
            row_layout->setSpacing(spacing);
            auto* text_label = new QLabel(label, row_container);
            text_label->setMinimumWidth(labelWidth);
            text_label->setMaximumWidth(labelMaxWidth);
            row_layout->addWidget(text_label);
            row_layout->addWidget(row_widget, 1);
            control_layout->addWidget(row_container);
        };

        {
            auto* spin = new QSpinBox(control_card);
            spin->setRange(0, 9999);
            auto* button = new QPushButton(QStringLiteral("切换"), control_card);
            addControlRow(QStringLiteral("目标"), makeRowWidget({spin, button}, control_card));
            QObject::connect(button, &QPushButton::clicked, control_card, [spin]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    ctx->follow(static_cast<uint32_t>(spin->value()));
                }
            });
        }

        {
            auto* spin = new QDoubleSpinBox(control_card);
            spin->setRange(1.0, 180.0);
            spin->setDecimals(1);
            spin->setSingleStep(1.0);
            auto* button = new QPushButton(QStringLiteral("应用"), control_card);
            addControlRow(QStringLiteral("视场"), makeRowWidget({spin, button}, control_card));
            QObject::connect(button, &QPushButton::clicked, control_card, [spin]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    ctx->setFOV(static_cast<float>(spin->value()));
                }
            });
        }

        // 头灯调节：开关 + 亮度
        {
            auto* slider = new QSlider(Qt::Horizontal, control_card);
            slider->setRange(0, 100);
            slider->setSingleStep(1);
            slider->setPageStep(5);
            slider->setMinimumWidth(scalePx(120));

            auto* check = new QCheckBox(QStringLiteral("启用"), control_card);
            check->setChecked(true);

            // 初始化值
            if (auto ctx = AlphaRay::CameraContext::getContext()) {
                float intensity = ctx->getHeadlightIntensity();
                slider->setValue(static_cast<int>(intensity * 100.0f));
            } else {
                slider->setValue(40);
            }

            auto updateBackend = [slider, check]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    float intensity = static_cast<float>(slider->value()) / 100.0f;
                    ctx->setHeadlight(check->isChecked(), intensity);
                }
            };
            QObject::connect(slider, &QSlider::valueChanged, control_card, [updateBackend](int) {
                updateBackend();
            });
            QObject::connect(check, &QCheckBox::toggled, control_card, [updateBackend](bool) {
                updateBackend();
            });

            addControlRow(QStringLiteral("相机灯"), makeRowWidget({slider, check}, control_card));
        }

        {
            auto* near_spin = new QDoubleSpinBox(control_card);
            near_spin->setRange(0.001, 10.0);
            near_spin->setDecimals(3);
            near_spin->setSingleStep(0.01);
            auto* far_spin = new QDoubleSpinBox(control_card);
            far_spin->setRange(1.0, 10000.0);
            far_spin->setDecimals(2);
            far_spin->setSingleStep(1.0);
            auto* button = new QPushButton(QStringLiteral("应用"), control_card);
            addControlRow(QStringLiteral("范围"), makeRowWidget({near_spin, far_spin, button}, control_card));
            QObject::connect(button, &QPushButton::clicked, control_card, [near_spin, far_spin]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    ctx->setNearFar(static_cast<float>(near_spin->value()), static_cast<float>(far_spin->value()));
                }
            });
        }

        {
            auto* spin_x = new QDoubleSpinBox(control_card);
            auto* spin_y = new QDoubleSpinBox(control_card);
            auto* spin_z = new QDoubleSpinBox(control_card);
            spin_x->setRange(-10000.0, 10000.0);
            spin_y->setRange(-10000.0, 10000.0);
            spin_z->setRange(-10000.0, 10000.0);
            spin_x->setDecimals(3);
            spin_y->setDecimals(3);
            spin_z->setDecimals(3);
            auto* button = new QPushButton(QStringLiteral("应用"), control_card);
            addControlRow(QStringLiteral("位置"), makeRowWidget({spin_x, spin_y, spin_z, button}, control_card));
            QObject::connect(button, &QPushButton::clicked, control_card, [spin_x, spin_y, spin_z]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    ctx->move(Vector3f{static_cast<float>(spin_x->value()),
                                       static_cast<float>(spin_y->value()),
                                       static_cast<float>(spin_z->value())});
                }
            });
        }

        {
            auto* yaw_spin = new QDoubleSpinBox(control_card);
            auto* pitch_spin = new QDoubleSpinBox(control_card);
            yaw_spin->setRange(-360.0, 360.0);
            pitch_spin->setRange(-360.0, 360.0);
            yaw_spin->setDecimals(2);
            pitch_spin->setDecimals(2);
            auto* button = new QPushButton(QStringLiteral("应用"), control_card);
            addControlRow(QStringLiteral("旋转"), makeRowWidget({yaw_spin, pitch_spin, button}, control_card));
            QObject::connect(button, &QPushButton::clicked, control_card, [yaw_spin, pitch_spin]() {
                if (auto ctx = AlphaRay::CameraContext::getContext()) {
                    ctx->rotate(static_cast<float>(yaw_spin->value()), static_cast<float>(pitch_spin->value()));
                }
            });
        }

        layout->addWidget(createSectionLabel(QStringLiteral("矩阵")));
        auto* matrix_card = new QFrame(widget);
        matrix_card->setObjectName(QStringLiteral("RenderUICard"));
        auto* matrix_layout = new QVBoxLayout(matrix_card);
        matrix_layout->setContentsMargins(margin, margin, margin, margin);
        matrix_layout->setSpacing(spacing);

        auto* view_button = new QPushButton(QStringLiteral("获取视图矩阵"), matrix_card);
        auto* proj_button = new QPushButton(QStringLiteral("获取投影矩阵"), matrix_card);
        m_viewMatrixEdit = new QPlainTextEdit(matrix_card);
        m_projectionMatrixEdit = new QPlainTextEdit(matrix_card);
        m_viewMatrixEdit->setReadOnly(true);
        m_projectionMatrixEdit->setReadOnly(true);
        matrix_layout->addWidget(view_button);
        matrix_layout->addWidget(m_viewMatrixEdit);
        matrix_layout->addWidget(proj_button);
        matrix_layout->addWidget(m_projectionMatrixEdit);
        layout->addWidget(matrix_card);

        QObject::connect(view_button, &QPushButton::clicked, matrix_card, [this]() {
            if (auto ctx = AlphaRay::CameraContext::getContext()) {
                m_viewMatrixEdit->setPlainText(formatMatrixText(ctx->getViewMatrix()));
            }
        });
        QObject::connect(proj_button, &QPushButton::clicked, matrix_card, [this]() {
            if (auto ctx = AlphaRay::CameraContext::getContext()) {
                m_projectionMatrixEdit->setPlainText(formatMatrixText(ctx->getProjectionMatrix()));
            }
        });

        layout->addWidget(createSectionLabel(QStringLiteral("组可见性")));
        auto* visibility_card = new QFrame(widget);
        visibility_card->setObjectName(QStringLiteral("RenderUICard"));
        auto* visibility_layout = new QHBoxLayout(visibility_card);
        visibility_layout->setContentsMargins(margin, margin, margin, margin);
        visibility_layout->setSpacing(spacing);
        for (int i = 0; i < static_cast<int>(m_groupVisibilityChecks.size()); ++i) {
                auto* checkbox = new QCheckBox(QStringLiteral("组 %1").arg(i), visibility_card);
            checkbox->setChecked(i < 3);
            QObject::connect(checkbox, &QCheckBox::toggled, visibility_card, [this](bool) { updateGroupVisibilityFromUI(); });
            m_groupVisibilityChecks[i] = checkbox;
            visibility_layout->addWidget(checkbox);
        }
        visibility_layout->addStretch();
        layout->addWidget(visibility_card);

        layout->addStretch();
        return widget;
    }

    void applyInitialOptions() {
        m_scenePathEdit->setText(QString::fromStdString(m_defaults.sceneConfig));
        m_kinematicsPathEdit->setText(QString::fromStdString(m_defaults.kinematicsConfig));
        m_endpointEdit->setText(QString::fromStdString(m_defaults.trainingEndpoint));
        m_envSpin->setValue(static_cast<int>(m_defaults.trainingEnvs));
        m_frameWidthSpin->setValue(static_cast<int>(m_defaults.trainingWidth));
        m_physicsHzSpin->setValue(m_defaults.physicsHz);
        updateControlStates();
        validateInputs();
    }

    void updateControlStates() {
        auto mode = currentMode();
        bool scene_enabled   = (mode == Mode::Scene);
        bool physic_enabled  = (mode == Mode::Physic);
        bool training_enabled = (mode == Mode::Training);
        m_kinematicsPathEdit->setEnabled(scene_enabled);
        m_endpointEdit->setEnabled(training_enabled);
        m_envSpin->setEnabled(training_enabled);
        m_frameWidthSpin->setEnabled(training_enabled);
        if (m_spacingSpin) m_spacingSpin->setEnabled(training_enabled);
        if (m_labelsEdit) m_labelsEdit->setEnabled(training_enabled);
        m_physicsHzSpin->setEnabled(physic_enabled);
        validateInputs();
    }

    void browsePath(QLineEdit* line, bool file) {
        QFileDialog dialog(&m_mainWindow);
        dialog.setOptions(QFileDialog::DontUseNativeDialog);
        dialog.setDirectory(line->text().isEmpty() ? m_initialWorkingDir : line->text());
        const int dialogWidth  = scalePx(900);
        const int dialogHeight = scalePx(600);
        dialog.resize(dialogWidth, dialogHeight);
        dialog.setMinimumSize(dialogWidth, dialogHeight);
        if (file) {
            dialog.setFileMode(QFileDialog::ExistingFile);
            dialog.setWindowTitle(QStringLiteral("选择文件"));
        } else {
            dialog.setFileMode(QFileDialog::Directory);
            dialog.setWindowTitle(QStringLiteral("选择目录"));
            dialog.setOption(QFileDialog::ShowDirsOnly, true);
        }
        if (dialog.exec() == QDialog::Accepted) {
            const auto files = dialog.selectedFiles();
            if (!files.isEmpty()) {
                line->setText(files.first());
            }
        }
        if (!m_initialWorkingDir.isEmpty()) {
            QDir::setCurrent(m_initialWorkingDir);
        }
    }

    void syncConfigControls() {
        auto config = Bee::g_runtime_global_context.m_config_manager;
        const bool enabled = static_cast<bool>(config);
        auto syncSpin = [&](QDoubleSpinBox* spin, double value) {
            if (!spin) return;
            spin->setEnabled(enabled);
            QSignalBlocker blocker(spin);
            if (enabled) {
                spin->setValue(value);
            }
        };
        auto syncCheck = [&](QCheckBox* check, bool value) {
            if (!check) return;
            check->setEnabled(enabled);
            QSignalBlocker blocker(check);
            if (enabled) {
                check->setChecked(value);
            }
        };
        if (enabled) {
            syncSpin(m_lightScaleSpin, config->light_intensity_scale);
            syncSpin(m_minBiasSpin, config->min_depth_bias);
            syncSpin(m_maxBiasSpin, config->max_depth_bias);
            syncSpin(m_iblScaleSpin, config->ibl_scale_ratio);
            syncSpin(m_depthMinSpin, config->depth_vis_min);
            syncSpin(m_depthMaxSpin, config->depth_vis_max);
            syncSpin(m_depthGammaSpin, config->depth_vis_gamma);
            syncCheck(m_gammaCheck, config->use_gamma_correction);
            syncCheck(m_toneCheck, config->use_tone_mapping);
            syncCheck(m_accumCheck, config->accumulated);
            syncCheck(m_showDiCheck, config->use_di);
            syncCheck(m_showGiCheck, config->use_gi);
            syncCheck(m_depthLogCheck, config->depth_vis_log_scale);
            if (m_debugCombo) {
                m_debugCombo->setEnabled(true);
                QSignalBlocker blocker(m_debugCombo);
                m_debugCombo->setCurrentIndex(config->debug_mode);
            }
        } else {
            syncSpin(m_lightScaleSpin, 0.0);
            syncSpin(m_minBiasSpin, 0.0);
            syncSpin(m_maxBiasSpin, 0.0);
            syncSpin(m_iblScaleSpin, 0.0);
            syncSpin(m_depthMinSpin, 0.0);
            syncSpin(m_depthMaxSpin, 0.0);
            syncSpin(m_depthGammaSpin, 0.0);
            syncCheck(m_gammaCheck, false);
            syncCheck(m_toneCheck, false);
            syncCheck(m_accumCheck, false);
            syncCheck(m_showDiCheck, false);
            syncCheck(m_showGiCheck, false);
            syncCheck(m_depthLogCheck, false);
            if (m_debugCombo) {
                m_debugCombo->setEnabled(false);
            }
        }
    }

    void validateInputs() {
        auto checkFile = [](const QString& path) -> bool {
            if (path.isEmpty()) return false;
            QFileInfo info(path);
            return info.exists() && info.isFile();
        };

        QString warning;
        bool ok = true;

        const QString scene_path = m_scenePathEdit ? m_scenePathEdit->text().trimmed() : QString();
        if (!checkFile(scene_path)) {
            warning = QStringLiteral("场景文件缺失或无效。");
            ok      = false;
        }

        if (ok && currentMode() == Mode::Scene && m_kinematicsPathEdit) {
            const QString kin_path = m_kinematicsPathEdit->text().trimmed();
            if (!kin_path.isEmpty() && !checkFile(kin_path)) {
                warning = QStringLiteral("运动学文件路径无效。");
                ok      = false;
            }
        }

        if (m_startButton) {
            m_startButton->setEnabled(ok);
        }
        if (m_warningLabel) {
            m_warningLabel->setVisible(!ok);
            m_warningLabel->setText(warning);
        }
    }

    void updateGroupVisibilityFromUI() {
        if (!m_renderContext) {
            return;
        }
        std::vector<int> visible_groups;
        for (int i = 0; i < static_cast<int>(m_groupVisibilityChecks.size()); ++i) {
            if (m_groupVisibilityChecks[i] && m_groupVisibilityChecks[i]->isChecked()) {
                visible_groups.push_back(i);
            }
        }
        if (visible_groups.empty()) {
            visible_groups.push_back(0);
        }
        m_renderContext->setGroupVisibility(visible_groups);
    }

    QString formatMatrixText(const Matrix4x4f& matrix) const {
        QStringList rows;
        for (int r = 0; r < 4; ++r) {
            rows << QStringLiteral("%1 %2 %3 %4")
                        .arg(matrix[r][0], 0, 'f', 3)
                        .arg(matrix[r][1], 0, 'f', 3)
                        .arg(matrix[r][2], 0, 'f', 3)
                        .arg(matrix[r][3], 0, 'f', 3);
        }
        return rows.join(QLatin1Char('\n'));
    }

    Mode currentMode() const {
        int idx = m_modeCombo->currentIndex();
        if (idx < 0) return Mode::Scene;
        return static_cast<Mode>(m_modeCombo->itemData(idx).toInt());
    }

    void waitForSwapchainReady() {
        QCoreApplication::processEvents(QEventLoop::AllEvents);
        m_renderWidget->ForceFramebufferResync();
        if (m_renderWidget->IsSwapchainReady()) return;
        QElapsedTimer timer;
        timer.start();
        while (!m_renderWidget->IsSwapchainReady() && timer.elapsed() < 1000) {
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
            m_renderWidget->ForceFramebufferResync();
        }
    }

    void startFrameLoop() {
        if (m_frameLoopRunning) return;
        m_renderWidget->StartFrameLoop([this]() { tickFrame(); });
        m_frameLoopRunning = true;
    }

    void stopFrameLoop() {
        if (!m_frameLoopRunning) return;
        m_renderWidget->StopFrameLoop();
        m_frameLoopRunning = false;
    }

    void tickFrame() {
        if (!m_renderContext) return;
        m_renderContext->updateUserAction();
        if (m_activeMode == Mode::Physic) {
            std::vector<std::vector<float>> frames;
            bool has = false;
            {
                std::lock_guard<std::mutex> lk(m_sharedFrames.m);
                if (m_sharedFrames.has_new.load(std::memory_order_relaxed)) {
                    frames.swap(m_sharedFrames.frames);
                    m_sharedFrames.has_new.store(false, std::memory_order_relaxed);
                    has = true;
                }
            }
            if (has) {
                m_renderContext->setPhysicFrames(std::move(frames));
            }
        }
        m_renderContext->updateScene();
        m_renderContext->drawFrame();
        updateFpsLabel();
    }

    void updateFpsLabel() {
        if (!m_fpsLabel) return;
        ++m_frameCounter;
        auto now = std::chrono::steady_clock::now();
        auto elapsed = now - m_lastFpsUpdate;
        if (elapsed >= std::chrono::milliseconds(500)) {
            double seconds = std::chrono::duration_cast<std::chrono::duration<double>>(elapsed).count();
            double fps = seconds > 0.0 ? static_cast<double>(m_frameCounter) / seconds : 0.0;
            m_fpsLabel->setText(QStringLiteral("帧率：%1 FPS").arg(fps, 0, 'f', 1));
            m_frameCounter = 0;
            m_lastFpsUpdate = now;
        }
    }

    bool reloadCurrentMode() {
        stopFrameLoop();
        stopPhysicsSimulation();
        if (m_renderContext) {
            m_renderContext->exitSync();
            m_renderContext->Release();
        }
        auto newContext = std::make_unique<AlphaRay::RenderContext>();
        bool ok = false;
        switch (currentMode()) {
            case Mode::Scene: ok = configureSceneMode(*newContext); break;
            case Mode::Physic: ok = configurePhysicMode(*newContext); break;
            case Mode::Training: ok = configureTrainingMode(*newContext); break;
        }
        if (!ok) {
            return false;
        }
        m_renderContext = std::move(newContext);
        m_renderWidget->SetRenderContext(m_renderContext.get());
        m_renderWidget->ForceFramebufferResync();
        updateGroupVisibilityFromUI();
        syncConfigControls();
        m_activeMode = currentMode();
        if (m_activeMode != Mode::Training) {
            showTrainingPanelMessage(QStringLiteral("训练流未启动"));
        }
        startFrameLoop();
        return true;
    }

    bool configureSceneMode(AlphaRay::RenderContext& context) {
        QString scene = m_scenePathEdit->text();
        std::string scene_path = resolvePath(scene.toStdString());
        if (scene.isEmpty() || !std::filesystem::exists(scene_path)) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("场景"), QStringLiteral("场景配置路径无效。"));
            return false;
        }
        context.setGroupVisibility({0, 1, 2});
        const auto rendererConfig = prepareRendererConfig(scene);
        context.Initialize(rendererConfig.toStdString());
        QString kin = m_kinematicsPathEdit->text();
        if (!kin.isEmpty() && std::filesystem::exists(kin.toStdString())) {
            context.setConfigFile(kin.toStdString());
            context.setUpdateMode(UpdateMode::Config);
        } else {
            context.setUpdateMode(UpdateMode::Static);
        }
        return true;
    }

    bool configureTrainingMode(AlphaRay::RenderContext& context) {
        QString scene = m_scenePathEdit->text();
        std::string scene_path = resolvePath(scene.toStdString());
        if (scene.isEmpty() || !std::filesystem::exists(scene_path)) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("训练"), QStringLiteral("场景配置路径无效。"));
            return false;
        }
        if (m_frameWidthSpin->value() <= 0) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("训练"), QStringLiteral("帧宽度必须大于 0。"));
            return false;
        }
        setUpAxisEnv("z");
        // 使用当前选择的场景生成配置（保持与其他模式一致）
        const auto rendererConfig = prepareRendererConfig(scene);
        AlphaRay::RenderContext::TrainingStreamOptions opts;
        opts.endpoint   = m_endpointEdit->text().toStdString();
        opts.numEnvs    = static_cast<size_t>(m_envSpin->value());
        opts.frameWidth = static_cast<size_t>(m_frameWidthSpin->value());
        opts.autoPlaceInstances = true;
        opts.instanceSpacing    = static_cast<float>(m_spacingSpin ? m_spacingSpin->value() : 2.0);
        // labels
        if (m_labelsEdit) {
            const auto text = m_labelsEdit->text().trimmed();
            if (!text.isEmpty()) {
                const auto parts = text.split(QLatin1Char(','), Qt::SkipEmptyParts);
                opts.labels.clear();
                for (auto p : parts) {
                    auto s = p.trimmed();
                    if (!s.isEmpty()) {
                        opts.labels.push_back(s.toStdString());
                    }
                }
            }
        }
        context.setSceneInstancesAuto(opts.numEnvs, opts.instanceSpacing);
        context.Initialize(rendererConfig.toStdString());
        context.setTrainingStream(opts);
        context.setUpdateMode(UpdateMode::Training);
        updateTrainingPanel(opts);
        return true;
    }

    bool configurePhysicMode(AlphaRay::RenderContext& context) {
        QString scene = m_scenePathEdit->text();
        std::string scene_path = resolvePath(scene.toStdString());
        if (scene.isEmpty() || !std::filesystem::exists(scene_path)) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("物理"), QStringLiteral("场景配置路径无效。"));
            return false;
        }
        std::string model_path = m_hasModelOverride ? m_cliAlphaPhyModel : scene_path;
        if (m_hasModelOverride && (model_path.empty() || !std::filesystem::exists(model_path))) {
            QMessageBox::warning(&m_mainWindow,
                                 QStringLiteral("物理"),
                                 QStringLiteral("AlphaPHY 模型覆盖路径无效。"));
            return false;
        }
        const auto rendererConfig = prepareRendererConfig(scene);
        context.Initialize(rendererConfig.toStdString());
        context.setUpdateMode(UpdateMode::Physic);
        return startPhysicsSimulation(model_path);
    }

    bool startPhysicsSimulation(const std::string& model_path) {
        AlphaPHYFfiResult result{};
        char errbuf[1024] = {0};
        result.code = Ok;
        result.err_msg = errbuf;
        result.err_msg_size = sizeof(errbuf);
        stopPhysicsSimulation();
        m_phyModel = alphaphy_load_model(model_path.c_str(), &result);
        if (!m_phyModel) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("物理"), QString::fromUtf8(errbuf));
            return false;
        }
        m_phyInstance = alphaphy_new_instance(m_phyModel);
        if (!m_phyInstance) {
            QMessageBox::warning(&m_mainWindow, QStringLiteral("物理"), QStringLiteral("AlphaPHY 实例创建失败"));
            alphaphy_free_model(const_cast<AlphaPHYModel*>(m_phyModel));
            m_phyModel = nullptr;
            return false;
        }
        populateJointState();
        {
            std::lock_guard<std::mutex> lk(m_sharedFrames.m);
            m_sharedFrames.frames.clear();
        }
        m_sharedFrames.seq.store(0, std::memory_order_relaxed);
        m_sharedFrames.has_new.store(false, std::memory_order_relaxed);
        m_sharedFrames.stop.store(false, std::memory_order_relaxed);
        double hz = m_physicsHzSpin->value();
        m_physicsThread = std::thread(&AlphaRayDemoApp::physicsThreadLoop, this, hz);
        return true;
    }

    void populateJointState() {
        m_jointState.joints.clear();
        m_jointState.latest_positions.assign(alphaphy_get_num_dof_positions(m_phyInstance), 0.0f);
        m_jointState.manual_positions = m_jointState.latest_positions;
        m_jointState.paused.store(false);
        m_jointState.apply_request.store(false);
        size_t joint_count = alphaphy_get_num_joints(m_phyModel);
        size_t dof_offset = 0;
        for (size_t ji = 0; ji < joint_count; ++ji) {
            size_t dof_count = 0;
            if (alphaphy_get_joint_num_dof_pos(m_phyModel, ji, &dof_count) != Ok || dof_count == 0) continue;
            AlphaRay::JointInfo info;
            info.name        = "joint_" + std::to_string(ji);
            info.joint_index = ji;
            info.dof_count   = dof_count;
            info.dof_offset  = dof_offset;
            m_jointState.joints.push_back(info);
            dof_offset += dof_count;
        }
        if (m_jointWidget) {
            m_jointWidget->update();
        }
    }

    void physicsThreadLoop(double physics_hz) {
        using clock = std::chrono::steady_clock;
        const double dt = 1.0 / std::max(1.0, physics_hz);
        size_t num_dof_pos = alphaphy_get_num_dof_positions(m_phyInstance);
        auto publish_positions = [&](const Real* q) {
            if (!q || num_dof_pos == 0) return;
            std::vector<std::vector<float>> tmp(1);
            tmp[0].assign(q, q + num_dof_pos);
            std::lock_guard<std::mutex> lk(m_sharedFrames.m);
            m_sharedFrames.frames.swap(tmp);
            m_sharedFrames.has_new.store(true, std::memory_order_relaxed);
            m_sharedFrames.seq.fetch_add(1, std::memory_order_relaxed);
            {
                std::lock_guard<std::mutex> lock(m_jointState.m);
                m_jointState.latest_positions.assign(q, q + num_dof_pos);
                if (!m_jointState.paused.load(std::memory_order_relaxed)) {
                    m_jointState.manual_positions = m_jointState.latest_positions;
                }
            }
        };

        auto apply_override = [&]() {
            if (!m_jointState.paused.load(std::memory_order_relaxed)) return;
            std::vector<float> manual;
            {
                std::lock_guard<std::mutex> lock(m_jointState.m);
                manual = m_jointState.manual_positions;
            }
            if (manual.size() != num_dof_pos) return;
            for (const auto& info : m_jointState.joints) {
                if (info.dof_count == 0 || info.dof_offset + info.dof_count > manual.size()) continue;
                std::vector<Real> values(info.dof_count);
                std::vector<Real> zeros(info.dof_count, static_cast<Real>(0.0f));
                for (size_t k = 0; k < info.dof_count; ++k) {
                    values[k] = static_cast<Real>(manual[info.dof_offset + k]);
                }
                alphaphy_set_joint_dof_pos(m_phyModel, m_phyInstance, info.joint_index, values.data());
                alphaphy_set_joint_dof_vel(m_phyModel, m_phyInstance, info.joint_index, zeros.data());
            }
            const Real* q = nullptr;
            if (alphaphy_get_dof_positions(m_phyInstance, &q) == Ok) {
                publish_positions(q);
            }
        };

        auto last = clock::now();
        double acc = 0.0;
        while (!m_sharedFrames.stop.load(std::memory_order_relaxed)) {
            auto now = clock::now();
            acc += std::chrono::duration<double>(now - last).count();
            last = now;
            if (acc > 0.25) acc = 0.25;
            if (m_jointState.paused.load(std::memory_order_relaxed)) {
                if (m_jointState.apply_request.exchange(false)) {
                    apply_override();
                }
                std::this_thread::sleep_for(std::chrono::milliseconds(1));
                continue;
            }
            while (acc + 1e-9 >= dt) {
                alphaphy_step(m_phyModel, m_phyInstance);
                acc -= dt;
            }
            const Real* q = nullptr;
            if (alphaphy_get_dof_positions(m_phyInstance, &q) == Ok && q && num_dof_pos) {
                publish_positions(q);
            }
            std::this_thread::sleep_for(std::chrono::milliseconds(1));
        }
    }

    void stopPhysicsSimulation() {
        if (m_phyInstance || m_phyModel) {
            m_sharedFrames.stop.store(true, std::memory_order_relaxed);
        }
        if (m_physicsThread.joinable()) {
            m_physicsThread.join();
        }
        if (m_phyInstance) {
            alphaphy_free_instance(m_phyInstance);
            m_phyInstance = nullptr;
        }
        if (m_phyModel) {
            alphaphy_free_model(const_cast<AlphaPHYModel*>(m_phyModel));
            m_phyModel = nullptr;
        }
    }

    void updateTrainingPanel(const AlphaRay::RenderContext::TrainingStreamOptions& opts) {
        if (!m_trainingDock) return;
        AlphaRay::TrainingStreamPanelConfig cfg;
        cfg.endpoint       = opts.endpoint;
        cfg.active_envs    = opts.numEnvs;
        cfg.requested_envs = opts.numEnvs;
        cfg.frame_width    = opts.frameWidth;
        cfg.labels         = opts.labels;
        m_trainingDock->setWidget(new AlphaRay::TrainingStreamPanelWidget(cfg, m_trainingDock));
    }

    void showTrainingPanelMessage(const QString& text) {
        if (!m_trainingDock) return;
        auto* placeholder = new QWidget(m_trainingDock);
        placeholder->setObjectName(QStringLiteral("RenderUIPanel"));
        auto* layout = new QVBoxLayout(placeholder);
        const int margin = scalePx(18);
        layout->setContentsMargins(margin, margin, margin, margin);
        layout->setSpacing(scalePx(8));
        auto* label = new QLabel(text, placeholder);
        label->setWordWrap(true);
        layout->addWidget(label);
        layout->addStretch();
        m_trainingDock->setWidget(placeholder);
    }

    void shutdown() {
        if (m_shutdown) return;
        m_shutdown = true;
        stopFrameLoop();
        stopPhysicsSimulation();
        if (m_renderContext) {
            m_renderContext->exitSync();
            m_renderContext->Release();
        }
    }

private:
    QApplication                                 m_app;
    QMainWindow                                   m_mainWindow;
    CommandLineOptions                            m_defaults;
    QString                                       m_initialWorkingDir;
    QString                                       m_defaultRendererConfig;
    std::vector<std::unique_ptr<QTemporaryFile>>  m_tempConfigFiles;
    double                                        m_uiScale{1.0};

    std::unique_ptr<AlphaRay::RenderContext>       m_renderContext;
    std::unique_ptr<AlphaRay::AlphaRayRenderWidget> m_renderWidget;
    std::string                                    m_cliAlphaPhyModel;
    bool                                           m_hasModelOverride{false};

    // Control widgets
    QComboBox*   m_modeCombo{nullptr};
    QLineEdit*   m_scenePathEdit{nullptr};
    QLineEdit*   m_kinematicsPathEdit{nullptr};
    QLineEdit*   m_endpointEdit{nullptr};
    QSpinBox*    m_envSpin{nullptr};
    QSpinBox*    m_frameWidthSpin{nullptr};
    QDoubleSpinBox* m_spacingSpin{nullptr};
    QDoubleSpinBox* m_physicsHzSpin{nullptr};
    QPushButton* m_startButton{nullptr};
    QLabel*      m_warningLabel{nullptr};
    QLineEdit*   m_labelsEdit{nullptr};

    // Docks
    QDockWidget* m_infoDock{nullptr};
    QDockWidget* m_cameraDock{nullptr};
    QDockWidget* m_jointDock{nullptr};
    QDockWidget* m_trainingDock{nullptr};

    QLabel*      m_fpsLabel{nullptr};
    AlphaRay::JointUIState m_jointState;
    AlphaRay::JointInspectorWidget* m_jointWidget{nullptr};
    QPlainTextEdit* m_viewMatrixEdit{nullptr};
    QPlainTextEdit* m_projectionMatrixEdit{nullptr};
    std::array<QCheckBox*, 6> m_groupVisibilityChecks{};
    QDoubleSpinBox* m_lightScaleSpin{nullptr};
    QDoubleSpinBox* m_minBiasSpin{nullptr};
    QDoubleSpinBox* m_maxBiasSpin{nullptr};
    QDoubleSpinBox* m_iblScaleSpin{nullptr};
    QDoubleSpinBox* m_depthMinSpin{nullptr};
    QDoubleSpinBox* m_depthMaxSpin{nullptr};
    QDoubleSpinBox* m_depthGammaSpin{nullptr};
    QCheckBox*      m_gammaCheck{nullptr};
    QCheckBox*      m_toneCheck{nullptr};
    QCheckBox*      m_accumCheck{nullptr};
    QComboBox*      m_debugCombo{nullptr};
    QCheckBox*      m_showDiCheck{nullptr};
    QCheckBox*      m_showGiCheck{nullptr};
    QCheckBox*      m_depthLogCheck{nullptr};

    SharedFrames         m_sharedFrames;
    std::thread          m_physicsThread;
    const AlphaPHYModel* m_phyModel{nullptr};
    AlphaPHYInstance*    m_phyInstance{nullptr};

    Mode                 m_activeMode{Mode::Scene};
    bool                 m_frameLoopRunning{false};
    bool                 m_shutdown{false};

    std::chrono::steady_clock::time_point m_lastFpsUpdate{std::chrono::steady_clock::now()};
    int m_frameCounter{0};
};

} // namespace UnifiedDemo

int main(int argc, char** argv) {
    using namespace UnifiedDemo;
    CommandLineOptions options = parseArgs(argc, argv);
    AlphaRayDemoApp app(argc, argv, options);
    if (!app.initialize()) {
        return EXIT_FAILURE;
    }
    return app.exec();
}
