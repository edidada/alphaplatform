set(TARGET_NAME AlphaRayRuntime)
set(RUNTIME_DIR ${ENGINE_ROOT_DIR}/runtime)
set(RUNTIME_LIB_DIR ${RUNTIME_DIR}/lib)

set(_runtime_lib_path "")
set(_runtime_lib_type "")

if(WIN32)
    set(_runtime_lib_shared "${RUNTIME_LIB_DIR}/AlphaRayRuntime.dll")
    set(_runtime_lib_implib "${RUNTIME_LIB_DIR}/AlphaRayRuntime.lib")
    set(_runtime_lib_static "${RUNTIME_LIB_DIR}/AlphaRayRuntime.lib")
    if(EXISTS "${_runtime_lib_shared}")
        set(_runtime_lib_path "${_runtime_lib_shared}")
        set(_runtime_lib_type SHARED)
    elseif(EXISTS "${_runtime_lib_static}")
        set(_runtime_lib_path "${_runtime_lib_static}")
        set(_runtime_lib_type STATIC)
    endif()
else()
    set(_runtime_lib_shared "${RUNTIME_LIB_DIR}/libAlphaRayRuntime.so")
    set(_runtime_lib_dylib "${RUNTIME_LIB_DIR}/libAlphaRayRuntime.dylib")
    set(_runtime_lib_static "${RUNTIME_LIB_DIR}/libAlphaRayRuntime.a")
    if(EXISTS "${_runtime_lib_shared}")
        set(_runtime_lib_path "${_runtime_lib_shared}")
        set(_runtime_lib_type SHARED)
    elseif(EXISTS "${_runtime_lib_dylib}")
        set(_runtime_lib_path "${_runtime_lib_dylib}")
        set(_runtime_lib_type SHARED)
    elseif(EXISTS "${_runtime_lib_static}")
        set(_runtime_lib_path "${_runtime_lib_static}")
        set(_runtime_lib_type STATIC)
    endif()
endif()

if(NOT _runtime_lib_path)
    message(FATAL_ERROR "AlphaRayRuntime prebuilt library not found in ${RUNTIME_LIB_DIR}. Place libAlphaRayRuntime.so/.a (or platform equivalent) there.")
endif()

add_library(AlphaRayRuntimeBinary ${_runtime_lib_type} IMPORTED GLOBAL)
set_target_properties(AlphaRayRuntimeBinary PROPERTIES IMPORTED_LOCATION "${_runtime_lib_path}")
if(WIN32 AND EXISTS "${_runtime_lib_implib}" AND _runtime_lib_type STREQUAL "SHARED")
    set_target_properties(AlphaRayRuntimeBinary PROPERTIES IMPORTED_IMPLIB "${_runtime_lib_implib}")
endif()

add_library(${TARGET_NAME} INTERFACE)
set_target_properties(${TARGET_NAME} PROPERTIES FOLDER "Engine")
target_link_libraries(${TARGET_NAME} INTERFACE AlphaRayRuntimeBinary)

message(STATUS "QT selected as backend")
target_compile_definitions(${TARGET_NAME} INTERFACE BEE_WINDOW_BACKEND_QT=1)
set(QT_COMPONENTS Core Gui Widgets)
if(UNIX AND NOT APPLE)
    list(APPEND QT_COMPONENTS X11Extras)
    find_package(Qt5 5.15.1 REQUIRED COMPONENTS Core Gui Widgets X11Extras)
    target_link_libraries(${TARGET_NAME} INTERFACE Qt5::Core Qt5::Gui Qt5::Widgets Qt5::X11Extras)
else()
    find_package(Qt6 6.7.3 REQUIRED COMPONENTS ${QT_COMPONENTS})
    target_link_libraries(${TARGET_NAME} INTERFACE Qt6::Core Qt6::Gui Qt6::Widgets)
    target_compile_definitions(${TARGET_NAME} INTERFACE VK_USE_PLATFORM_WIN32_KHR)
endif()
if(UNIX AND NOT APPLE)
    target_link_libraries(${TARGET_NAME} INTERFACE Qt5::X11Extras)
endif()
target_compile_definitions(${TARGET_NAME} INTERFACE QT_NO_KEYWORDS)

target_include_directories(${TARGET_NAME} INTERFACE
    ${RUNTIME_DIR}/include
    ${THIRD_PARTY_DIR}/stb_image
    ${THIRD_PARTY_DIR}/ktx/include
    ${THIRD_PARTY_DIR}/ktx/other_include
    ${THIRD_PARTY_DIR}/openusd/include
)

target_link_libraries(${TARGET_NAME} INTERFACE
    assimp
    pugixml-shared
    ${vulkan_lib}
    spdlog::spdlog_header_only
    ktx
    jansson
    ${pxr_usd_LIBRARY}
    ${pxr_sdf_LIBRARY}
    ${pxr_gf_LIBRARY}
    ${pxr_vt_LIBRARY}
)

find_package(ZeroMQ QUIET)
if (ZeroMQ_FOUND)
    message(STATUS "ZeroMQ found: enabling training stream support.")
    if (TARGET ZeroMQ::libzmq)
        target_link_libraries(${TARGET_NAME} INTERFACE ZeroMQ::libzmq)
    elseif (TARGET ZeroMQ::ZeroMQ)
        target_link_libraries(${TARGET_NAME} INTERFACE ZeroMQ::ZeroMQ)
    elseif (TARGET libzmq)
        target_link_libraries(${TARGET_NAME} INTERFACE libzmq)
    else()
        target_link_libraries(${TARGET_NAME} INTERFACE ${ZeroMQ_LIBRARIES})
    endif()
    if (ZeroMQ_INCLUDE_DIRS)
        target_include_directories(${TARGET_NAME} INTERFACE ${ZeroMQ_INCLUDE_DIRS})
    endif()
    target_compile_definitions(${TARGET_NAME} INTERFACE BEE_ENABLE_ZMQ=1)
else()
    message(STATUS "ZeroMQ not found: training stream support disabled.")
endif()

target_include_directories(${TARGET_NAME} INTERFACE ${THIRD_PARTY_DIR}/VulkanMemoryAllocator)
target_include_directories(${TARGET_NAME} INTERFACE ${THIRD_PARTY_DIR}/spdlog/include)

target_compile_definitions(${TARGET_NAME} INTERFACE _UNICODE UNICODE NOMINMAX)

if(EXISTS "${RUNTIME_LIB_DIR}")
    install(DIRECTORY "${RUNTIME_LIB_DIR}/"
        DESTINATION lib
        FILES_MATCHING
            PATTERN "libAlphaRayRuntime*.so*"
            PATTERN "libAlphaRayRuntime*.a"
            PATTERN "libAlphaRayRuntime*.dylib"
            PATTERN "AlphaRayRuntime*.lib"
            PATTERN "AlphaRayRuntime*.dll"
    )
endif()

install(DIRECTORY ${RUNTIME_DIR}/include/
    DESTINATION include/internal/
)
