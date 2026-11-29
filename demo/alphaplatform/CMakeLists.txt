set(TARGET_NAME alphaplatform)

file(GLOB UNIFIED_DEMO_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/source/*.cpp)

add_executable(${TARGET_NAME} ${UNIFIED_DEMO_SOURCES})

add_compile_definitions(BEE_ROOT_DIR=\"${BINARY_ROOT_DIR}\")

set_target_properties(${TARGET_NAME} PROPERTIES CXX_STANDARD 20 OUTPUT_NAME "alphaplatform" FOLDER "Engine")

target_include_directories(
  ${TARGET_NAME}
  PUBLIC $<BUILD_INTERFACE:${THIRD_PARTY_DIR}/stb_image>
         $<BUILD_INTERFACE:${ENGINE_ROOT_DIR}/3rdParty/VulkanMemoryAllocator>
         $<BUILD_INTERFACE:${ENGINE_ROOT_DIR}/3rdParty/AlphaPHY/include>
)

target_compile_definitions(${TARGET_NAME} PRIVATE VULKAN_BACKEND=1)

target_compile_options(${TARGET_NAME} PUBLIC "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/WX->")

target_link_libraries(${TARGET_NAME} PRIVATE AlphaRayRuntime)

# ensure Unicode settings on Windows
if(WIN32)
  target_compile_definitions(${TARGET_NAME} PUBLIC _UNICODE UNICODE NOMINMAX)
endif()

# Link AlphaPHY when available (Linux)
if(UNIX AND NOT APPLE)
  set(ALPHAPHY_LIB_DIR "${ENGINE_ROOT_DIR}/3rdParty/AlphaPHY/lib")
  target_link_directories(${TARGET_NAME} PRIVATE "${ALPHAPHY_LIB_DIR}")
  set(_alphaphy_rpath "\$ORIGIN/../lib")
  set_target_properties(${TARGET_NAME} PROPERTIES
    BUILD_RPATH "${_alphaphy_rpath}"
    INSTALL_RPATH "${_alphaphy_rpath}")
  target_link_options(${TARGET_NAME} PRIVATE "-Wl,-rpath,${_alphaphy_rpath}" "-Wl,-rpath-link,${ALPHAPHY_LIB_DIR}")
  unset(_alphaphy_rpath)
  target_link_libraries(${TARGET_NAME} PRIVATE -l:libalphaphy_ffi.so)
endif()
