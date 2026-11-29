set(TARGET_NAME ${SHADER_COMPILE_TARGET})
include(shaderCompile.cmake)
set_target_properties("${TARGET_NAME}" PROPERTIES FOLDER "Engine" )