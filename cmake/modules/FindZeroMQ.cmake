# Attempt to locate ZeroMQ (libzmq) without relying on vendor-provided CMake config.

find_package(PkgConfig QUIET)
if(PkgConfig_FOUND)
    pkg_check_modules(PC_ZeroMQ QUIET libzmq)
endif()

find_path(ZeroMQ_INCLUDE_DIR
    NAMES zmq.h
    HINTS ${PC_ZeroMQ_INCLUDE_DIRS}
)

find_library(ZeroMQ_LIBRARY
    NAMES zmq libzmq
    HINTS ${PC_ZeroMQ_LIBRARY_DIRS}
)

set(ZeroMQ_INCLUDE_DIRS ${ZeroMQ_INCLUDE_DIR})
set(ZeroMQ_LIBRARIES ${ZeroMQ_LIBRARY})

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(ZeroMQ
    REQUIRED_VARS ZeroMQ_LIBRARY ZeroMQ_INCLUDE_DIR
)

if(ZeroMQ_FOUND AND NOT TARGET ZeroMQ::libzmq)
    add_library(ZeroMQ::libzmq UNKNOWN IMPORTED)
    set_target_properties(ZeroMQ::libzmq PROPERTIES
        IMPORTED_LOCATION "${ZeroMQ_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${ZeroMQ_INCLUDE_DIR}"
    )
endif()
