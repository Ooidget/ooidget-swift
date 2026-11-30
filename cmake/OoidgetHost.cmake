# The application host - ooidget-native's app/ - built by a project: its CMakeLists.txt sets OOIDGET_CORE_DIR and
# OOIDGET_NATIVE_DIR (the two checkouts), then includes this file. build.sh builds such a project, then installs the
# library, header and ooidget-app.pc from <build>/ooidget-native/app into <build>/prefix, where Swift finds them.
# OOIDGET_APP_TESTS (off unless the project turns it on first): the host's tests too, and ooidget_app_drive, the driver
# an app's input tests run.
set(OOIDGET_APP ON CACHE BOOL "" FORCE)
option(OOIDGET_APP_TESTS "Build the host's tests and its driver" OFF)

enable_testing()
add_subdirectory("${OOIDGET_NATIVE_DIR}" ooidget-native EXCLUDE_FROM_ALL)

add_custom_target(ooidget_swift_host ALL)
add_dependencies(ooidget_swift_host ooidget_app)
set(at_the_top ooidget_app)
if(OOIDGET_APP_TESTS)
    add_dependencies(ooidget_swift_host ooidget_app_programs)
    list(APPEND at_the_top ooidget_app_drive)
endif()
# (the library and the driver at the build folder's top; a multi-config build, MSVC's, adds its configuration's folder)
set_target_properties(${at_the_top} PROPERTIES LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}" RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
                                               ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")
