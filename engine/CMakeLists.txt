cmake_minimum_required(VERSION 3.19)

set(THIRD_PARTY_DIR "${ENGINE_ROOT_DIR}/3rdParty")
set(ENGINE_ASSET_DIR "asset")
set(CONFIG_DIR "configs")
set(SHADER_INCLUDE_FOLDER "${ENGINE_ROOT_DIR}/shader/glsl")

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

set(vulkan_include "${THIRD_PARTY_DIR}/VulkanSDK/include")
add_compile_definitions("VULKAN_BACKEND=1")
#Vulkan SDK
if(WIN32)
    set(vulkan_lib "${THIRD_PARTY_DIR}/VulkanSDK/lib/Windows/vulkan-1.lib")
    set(glslangValidator "${THIRD_PARTY_DIR}/VulkanSDK/binary/Windows/glslangValidator.exe")
else()
    set(vulkan_lib "${THIRD_PARTY_DIR}/VulkanSDK/lib/Linux/libvulkan.so.1")
    set(glslangValidator "${THIRD_PARTY_DIR}/VulkanSDK/binary/Linux/glslangValidator")
endif()

# Rely on system VK_LAYER_PATH for validation layers; only define when explicitly provided.
if(DEFINED BEE_VK_LAYER_PATH AND NOT "${BEE_VK_LAYER_PATH}" STREQUAL "")
    add_compile_definitions("BEE_VK_LAYER_PATH=${BEE_VK_LAYER_PATH}")
endif()


ADD_SUBDIRECTORY(${THIRD_PARTY_DIR})

set(SHADER_COMPILE_TARGET BeeShaderCompile)
set(ENGINE_RUNTIME AlphaRayRuntime)

add_custom_target(file-copy)
ADD_SUBDIRECTORY(shader)
ADD_SUBDIRECTORY(runtime)
# ADD_SUBDIRECTORY(editor)

add_dependencies(${ENGINE_RUNTIME} ${SHADER_COMPILE_TARGET})
add_dependencies(${ENGINE_RUNTIME} file-copy)

target_compile_options(${ENGINE_RUNTIME} INTERFACE "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/permissive->")
target_compile_options(${ENGINE_RUNTIME} INTERFACE "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/WX->")
target_compile_options(${ENGINE_RUNTIME} BEFORE INTERFACE "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/MP>")

set(RELEASE_LIB_DIR "${CMAKE_LIBRARY_OUTPUT_DIRECTORY}")
set(RUNTIME_PREBUILT_LIB_DIR "${ENGINE_ROOT_DIR}/runtime/lib")
set(ALPHAPHY_PREBUILT_LIB_DIR "${ENGINE_ROOT_DIR}/3rdParty/AlphaPHY/lib")

file(GLOB RUNTIME_PREBUILT_LIBS
    "${RUNTIME_PREBUILT_LIB_DIR}/*.so"
    "${RUNTIME_PREBUILT_LIB_DIR}/*.so.*"
    "${RUNTIME_PREBUILT_LIB_DIR}/*.dylib"
    "${RUNTIME_PREBUILT_LIB_DIR}/*.a"
    "${RUNTIME_PREBUILT_LIB_DIR}/*.lib"
    "${RUNTIME_PREBUILT_LIB_DIR}/*.dll"
)
file(GLOB ALPHAPHY_PREBUILT_LIBS
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.so"
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.so.*"
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.dylib"
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.a"
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.lib"
    "${ALPHAPHY_PREBUILT_LIB_DIR}/*.dll"
)

add_custom_target(sync_release_libs ALL
    COMMAND ${CMAKE_COMMAND} -E make_directory "${RELEASE_LIB_DIR}"
)
if(RUNTIME_PREBUILT_LIBS)
    add_custom_command(TARGET sync_release_libs
        COMMAND ${CMAKE_COMMAND} -E copy_if_different ${RUNTIME_PREBUILT_LIBS} "${RELEASE_LIB_DIR}"
    )
endif()
if(ALPHAPHY_PREBUILT_LIBS)
    add_custom_command(TARGET sync_release_libs
        COMMAND ${CMAKE_COMMAND} -E copy_if_different ${ALPHAPHY_PREBUILT_LIBS} "${RELEASE_LIB_DIR}"
    )
endif()

if(UNIX AND NOT APPLE) 
    set(output_dir "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
else()
    if(${CMAKE_GENERATOR} MATCHES "Visual Studio*")
    set(output_dir "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/$<CONFIG>")
    else()
        set(output_dir "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
    endif ()
endif()

message(STATUS ${config_files})

add_custom_command( 
    TARGET file-copy
    POST_BUILD 
    COMMAND ${CMAKE_COMMAND} -E copy_directory ${CMAKE_CURRENT_SOURCE_DIR}/resource ${output_dir}/resource
    DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/resource
)
