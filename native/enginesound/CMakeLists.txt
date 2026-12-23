# EngineSound GDExtension (D-932). Built by scripts/build_enginesound.ps1; the
# DLL goes to native/bin/ and is loaded through native/enginesound.gdextension.
cmake_minimum_required(VERSION 3.17)
project(enginesound LANGUAGES CXX)

set(GODOTCPP_TARGET "template_release" CACHE STRING "" FORCE)
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/profile.json" CACHE STRING "" FORCE)
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../third_party/godot-cpp godot-cpp)

add_library(enginesound SHARED enginesound.cpp)
target_link_libraries(enginesound PRIVATE godot-cpp)
target_compile_options(enginesound PRIVATE /EHsc /O2 /W3 /wd4244 /wd4267 /wd4505)
get_target_property(ES_RUNTIME godot-cpp MSVC_RUNTIME_LIBRARY)
set_target_properties(enginesound PROPERTIES
    CXX_STANDARD 17
    OUTPUT_NAME "enginesound.windows.x86_64"
    RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/../bin>")
if(ES_RUNTIME)
    set_target_properties(enginesound PROPERTIES MSVC_RUNTIME_LIBRARY "${ES_RUNTIME}")
endif()

add_executable(enginesound_test test_native.cpp)
set_target_properties(enginesound_test PROPERTIES CXX_STANDARD 17)
target_compile_options(enginesound_test PRIVATE /EHsc /O2 /W3 /wd4244 /wd4267 /wd4505)
