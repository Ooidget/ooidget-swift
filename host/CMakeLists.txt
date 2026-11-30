# The host alone, for an app with no native code of its own (build.sh without --host). The checkouts are found beside
# ooidget-swift's, or where OOIDGET_CORE_DIR and OOIDGET_NATIVE_DIR say.
cmake_minimum_required(VERSION 3.22)
project(ooidget_swift_host LANGUAGES C CXX)

set(beside "${CMAKE_CURRENT_SOURCE_DIR}/../..")
set(OOIDGET_CORE_DIR "${beside}/ooidget-core" CACHE PATH "ooidget-core's checkout")
set(OOIDGET_NATIVE_DIR "${beside}/ooidget-native" CACHE PATH "ooidget-native's checkout")

include("${CMAKE_CURRENT_SOURCE_DIR}/../cmake/OoidgetHost.cmake")
