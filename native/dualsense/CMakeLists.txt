# DualSensePad GDExtension (D-930). Built by scripts/build_dualsense.ps1; the
# DLL goes to native/bin/ and is loaded through native/dualsense.gdextension.
cmake_minimum_required(VERSION 3.17)
project(dualsense LANGUAGES CXX)

set(GODOTCPP_TARGET "template_release" CACHE STRING "" FORCE)
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/profile.json" CACHE STRING "" FORCE)
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../third_party/godot-cpp godot-cpp)

add_library(dualsense SHARED dualsense.cpp)
target_link_libraries(dualsense PRIVATE godot-cpp hid setupapi ole32)
target_compile_options(dualsense PRIVATE /EHsc /W3 /wd4244 /wd4267)
get_target_property(DS_RUNTIME godot-cpp MSVC_RUNTIME_LIBRARY)
set_target_properties(dualsense PROPERTIES
    CXX_STANDARD 17
    OUTPUT_NAME "dualsense.windows.x86_64"
    RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/../bin>")
if(DS_RUNTIME)
    set_target_properties(dualsense PROPERTIES MSVC_RUNTIME_LIBRARY "${DS_RUNTIME}")
endif()

add_executable(dualsense_test test_native.cpp)
set_target_properties(dualsense_test PROPERTIES CXX_STANDARD 17)
