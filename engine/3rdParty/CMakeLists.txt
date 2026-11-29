set(third_party_folder "3rdParty")

IF(NOT TARGET assimp)
    option(BUILD_SHARED_LIBS "" ON)
    # Build assimp with its bundled zlib so we get a PIC-capable lib even when linking shared modules
    set(ASSIMP_BUILD_ZLIB ON CACHE BOOL "Use bundled zlib for assimp to avoid non-PIC system libs" FORCE)

    # for macos
    if(APPLE)
        option(ASSIMP_BUILD_FRAMEWORK "" OFF)
    else()
        option(ASSIMP_BUILD_FRAMEWORK "" OFF)
    endif()

    option(ASSIMP_BUILD_TESTS "" OFF)
    option(ASSIMP_INSTALL "" ON)
    option(ASSIMP_WARNINGS_AS_ERRORS "" OFF)

    # set(BUILD_SHARED_LIBS ON)
    include_directories(${third_party_folder}/assimp/include)
    ADD_SUBDIRECTORY(assimp)
    set_target_properties(assimp PROPERTIES FOLDER ${third_party_folder}/assimp)
ENDIF()

if(NOT TARGET spdlog)
    ADD_SUBDIRECTORY(spdlog)
ENDIF()


if(NOT TARGET pugixml)
    set(BUILD_SHARED_LIBS_CACHE ${BUILD_SHARED_LIBS})
    set(BUILD_SHARED_LIBS ON CACHE INTERNAL "" FORCE)
    add_subdirectory(pugixml)
    set_target_properties(pugixml-shared PROPERTIES FOLDER ${third_party_folder}/pugixml)
    set(BUILD_SHARED_LIBS ${BUILD_SHARED_LIBS_CACHE} CACHE INTERNAL "" FORCE)
endif()

if(NOT TARGET ktx)
    add_subdirectory(ktx)
endif()

if(NOT TARGET jansson)
    # Disable unnecessary artifacts for in-tree builds
    set(JANSSON_BUILD_SHARED_LIBS OFF CACHE BOOL "Build Jansson as shared library" FORCE)
    set(JANSSON_EXAMPLES OFF CACHE BOOL "Build Jansson examples" FORCE)
    set(JANSSON_BUILD_DOCS OFF CACHE BOOL "Build Jansson documentation" FORCE)
    set(JANSSON_WITHOUT_TESTS ON CACHE BOOL "Disable Jansson tests" FORCE)

    add_subdirectory(jansson-2.14.1)
    set_target_properties(jansson PROPERTIES FOLDER ${third_party_folder}/jansson)

    # Expose generated headers to dependents
    target_include_directories(jansson INTERFACE
        $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/jansson-2.14.1/include>
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/jansson-2.14.1/src>
    )
endif()
