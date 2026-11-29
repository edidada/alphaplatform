set(TARGET_NAME ktx)

set(KTX_DIR ${CMAKE_CURRENT_SOURCE_DIR})

set(KTX_SOURCES
    ${KTX_DIR}/lib/texture.c
    ${KTX_DIR}/lib/hashlist.c
    ${KTX_DIR}/lib/checkheader.c
    ${KTX_DIR}/lib/swap.c
    ${KTX_DIR}/lib/memstream.c
    ${KTX_DIR}/lib/filestream.c)

add_library(${TARGET_NAME} STATIC ${KTX_SOURCES})
set_target_properties(${TARGET_NAME} PROPERTIES POSITION_INDEPENDENT_CODE ON)

target_include_directories(${TARGET_NAME}
    PUBLIC $<BUILD_INTERFACE:${THIRD_PARTY_DIR}/ktx/include>
    PUBLIC $<BUILD_INTERFACE:${THIRD_PARTY_DIR}/ktx/other_include>
)
