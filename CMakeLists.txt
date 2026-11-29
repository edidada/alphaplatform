cmake_minimum_required(VERSION 3.19)

PROJECT(AlphaRay)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake/modules")

set(CMAKE_CXX_STANDARD 20)
set(PROJ_ROOT_DIR ${CMAKE_CURRENT_SOURCE_DIR})
set(ENGINE_ROOT_DIR ${PROJ_ROOT_DIR}/engine)

set(BINARY_ROOT_DIR "${PROJ_ROOT_DIR}/target")
set(CMAKE_INSTALL_PREFIX "${BINARY_ROOT_DIR}/SDK")
# set ouput folder
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${BINARY_ROOT_DIR}/bin)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${BINARY_ROOT_DIR}/lib)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${BINARY_ROOT_DIR}/lib)

# Keep runtime libs discoverable from target/bin
set(CMAKE_BUILD_RPATH "\$ORIGIN/../lib")
set(CMAKE_INSTALL_RPATH "\$ORIGIN/../lib")

add_compile_definitions("PROJECT_ROOT_DIR=\"${PROJECT_SOURCE_DIR}\"")

# set(CMAKE_BINARY_DIR ${BINARY_ROOT_DIR})
add_definitions(-DWORKSPACE="${PROJ_ROOT_DIR}/workspace")

if(${CMAKE_BUILD_TYPE} MATCHES "Debug")
    #set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -g")
    add_definitions(-DDEBUG)
endif()

add_subdirectory(engine)

# demo excecutable
if(UNIX AND NOT APPLE)
    add_subdirectory(demo/alphaplatform)
endif()
