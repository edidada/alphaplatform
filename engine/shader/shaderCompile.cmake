set(working_dir ${CMAKE_CURRENT_SOURCE_DIR}/glsl)

option(HWRAYTRACING "Enable hardware raytracing" OFF)

file(GLOB_RECURSE glsl_files CONFIGURE_DEPENDS 
	"*.vert"
	"*.frag"
	# "*.glsl"
	"*.geom"
	"*.comp"
	"*.rchit"
	"*.rgen"
	"*.rmiss"
	)

file(GLOB_RECURSE glsl_include_files CONFIGURE_DEPENDS "*.glsl")

if (HWRAYTRACING)
	file(GLOB_RECURSE glsl_files_excluded CONFIGURE_DEPENDS "*/raster/*")
	file(GLOB_RECURSE glsl_include_excluded CONFIGURE_DEPENDS "*/raster/*.glsl")
else()
	file(GLOB_RECURSE glsl_files_excluded CONFIGURE_DEPENDS "*/hwrt/*")
	file(GLOB_RECURSE glsl_include_excluded CONFIGURE_DEPENDS "*/hwrt/*.glsl")
endif()

list(REMOVE_ITEM glsl_files ${glsl_files_excluded})
list(REMOVE_ITEM glsl_include_files ${glsl_include_excluded})

message("glsl_files: ${glsl_files}")
message("glsl_include_files: ${glsl_include_files}")

source_group(shader_source ${glsl_files})

if (HWRAYTRACING)
	set(GEN_DIR "${CMAKE_CURRENT_SOURCE_DIR}/generated/raytracing")
else()
	set(GEN_DIR "${CMAKE_CURRENT_SOURCE_DIR}/generated/raster")
endif()
if(NOT EXISTS ${GEN_DIR})
	file(MAKE_DIRECTORY ${GEN_DIR})
endif()

set(GEN_SPV_FILES "")
set(GEN_CPP_FILES "")

if(NOT EXISTS ${GEN_DIR}/spv)
	file(MAKE_DIRECTORY ${GEN_DIR}/spv)
endif()
if(NOT EXISTS ${GEN_DIR}/cpp)
	file(MAKE_DIRECTORY ${GEN_DIR}/cpp)
endif()

set(shader_compiler "${glslangValidator}")
set(cpp_generator "${CMAKE_CURRENT_SOURCE_DIR}/cppGenerator.cmake")

foreach(shader ${glsl_files})
	get_filename_component(SHADER_NAME ${shader} NAME_WE) #name without extension
	set(SPV_FILE "${GEN_DIR}/spv/${SHADER_NAME}.spv")
    set(CPP_FILE "${GEN_DIR}/cpp/${SHADER_NAME}.h")

	ADD_CUSTOM_COMMAND(
		OUTPUT ${SPV_FILE}
		COMMAND ${shader_compiler} --target-env vulkan1.3 -I${SHADER_INCLUDE_FOLDER} -V ${shader} -o ${SPV_FILE} 
		DEPENDS ${shader} ${glsl_include_files}
		WORKING_DIRECTORY ${working_dir}
	)
	list(APPEND GEN_SPV_FILES ${SPV_FILE})

	ADD_CUSTOM_COMMAND(
		OUTPUT ${CPP_FILE}
		COMMAND ${CMAKE_COMMAND} -DSPV_FILE_PATH=${SPV_FILE} -DOUT_PATH=${CPP_FILE} -DFILE_NAME=${SHADER_NAME} -P "${cpp_generator}"
		DEPENDS ${SPV_FILE}
		WORKING_DIRECTORY ${working_dir}
	)
	list(APPEND GEN_CPP_FILES ${CPP_FILE})

endforeach()
add_custom_target(${TARGET_NAME}
        DEPENDS ${GEN_SPV_FILES} ${GEN_CPP_FILES} SOURCES ${glsl_files})
message("added custom target ${TARGET_NAME}")
