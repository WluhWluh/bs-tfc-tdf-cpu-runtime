cmake_minimum_required(VERSION 3.22.1)
project(bs_tfc_tdf_cpu_runtime LANGUAGES C CXX ASM)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_C_STANDARD 11)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Deterministic static archives within this directory scope (strip timestamps/uid/gid)
set(CMAKE_C_ARCHIVE_CREATE "<CMAKE_AR> qcD <TARGET> <LINK_FLAGS> <OBJECTS>")
set(CMAKE_CXX_ARCHIVE_CREATE "<CMAKE_AR> qcD <TARGET> <LINK_FLAGS> <OBJECTS>")
set(CMAKE_ASM_ARCHIVE_CREATE "<CMAKE_AR> qcD <TARGET> <LINK_FLAGS> <OBJECTS>")

# Default CLI build: ON when invoked standalone, OFF when included via add_subdirectory()
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  set(_BS_TFC_TDF_CLI_DEFAULT ON)
else()
  set(_BS_TFC_TDF_CLI_DEFAULT OFF)
endif()
option(BS_TFC_TDF_BUILD_CLI "Build standalone bs_tfc_tdf_cli smoke executable" ${_BS_TFC_TDF_CLI_DEFAULT})

# Optional JNI symbol prefix override (defaults to Java_com_mardous_booming_playback_separation_BsTfcTdfNativeSessionJni)
set(BS_TFC_TDF_JNI_PREFIX "" CACHE STRING "Optional JNI symbol prefix for bs_tfc_tdf_jni.cpp")

# Vendored offline third-party root
if(NOT DEFINED BS_TFC_TDF_DEPS_ROOT)
  set(BS_TFC_TDF_DEPS_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/third_party")
endif()

set(TFLITE_ROOT "${BS_TFC_TDF_DEPS_ROOT}/litert_tflite")
set(XNNPACK_SOURCE_DIR "${BS_TFC_TDF_DEPS_ROOT}/XNNPACK")
set(CPUINFO_SOURCE_DIR "${BS_TFC_TDF_DEPS_ROOT}/cpuinfo")
set(PTHREADPOOL_SOURCE_DIR "${BS_TFC_TDF_DEPS_ROOT}/pthreadpool")
set(FXDIV_SOURCE_DIR "${BS_TFC_TDF_DEPS_ROOT}/FXdiv")
set(FP16_INCLUDE_DIR "${BS_TFC_TDF_DEPS_ROOT}/FP16/include")
set(FLATBUFFERS_INCLUDE_DIR "${BS_TFC_TDF_DEPS_ROOT}/flatbuffers/include")

# Minimal ARMv8.2 FP16 microkernels enabled strictly on arm64-v8a
if(ANDROID_ABI STREQUAL "arm64-v8a")
  set(BS_TFC_TDF_ENABLE_ARM64_FP16 ON)
else()
  set(BS_TFC_TDF_ENABLE_ARM64_FP16 OFF)
endif()

# Prefix-map root for reproducible builds (strips absolute checkout/build paths)
if(DEFINED BS_TFC_TDF_PREFIX_MAP_ROOT)
  set(_BS_TFC_TDF_PREFIX_ROOT "${BS_TFC_TDF_PREFIX_MAP_ROOT}")
else()
  set(_BS_TFC_TDF_PREFIX_ROOT "${CMAKE_CURRENT_SOURCE_DIR}")
endif()

# Scoped compile options (does not pollute parent project's CMAKE_*_FLAGS)
add_library(bs_tfc_tdf_common_compile_opts INTERFACE)
target_compile_options(bs_tfc_tdf_common_compile_opts INTERFACE
  $<$<COMPILE_LANGUAGE:C,CXX>:-ffunction-sections>
  $<$<COMPILE_LANGUAGE:C,CXX>:-fdata-sections>
  $<$<COMPILE_LANGUAGE:C,CXX>:-fno-unwind-tables>
  $<$<COMPILE_LANGUAGE:C,CXX>:-fno-asynchronous-unwind-tables>
  $<$<COMPILE_LANGUAGE:C,CXX>:-fvisibility=hidden>
  $<$<COMPILE_LANGUAGE:C,CXX>:-flto=thin>
  $<$<COMPILE_LANGUAGE:C,CXX>:-ffile-prefix-map=${_BS_TFC_TDF_PREFIX_ROOT}=.>
  $<$<COMPILE_LANGUAGE:C,CXX>:-ffile-prefix-map=${CMAKE_CURRENT_BINARY_DIR}=.build>
  $<$<COMPILE_LANGUAGE:CXX>:-fno-exceptions>
  $<$<COMPILE_LANGUAGE:CXX>:-fno-rtti>
  $<$<COMPILE_LANGUAGE:CXX>:-fvisibility-inlines-hidden>
  $<$<COMPILE_LANGUAGE:ASM>:-Wa,--noexecstack>
)

# Self-contained minimal targets (zero upstream CMake / Python / network calls)
include("${CMAKE_CURRENT_LIST_DIR}/cmake/cpuinfo_minimal.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/cmake/pthreadpool_minimal.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/cmake/xnnpack_minimal.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/cmake/tflite_minimal.cmake")

set(BS_TFC_TDF_LINK_FLAGS
  -flto=thin
  -Wl,--gc-sections
  -Wl,--icf=safe
  -Wl,--exclude-libs,ALL
  -Wl,--build-id=none
  -Wl,-z,noexecstack
  -Wl,-z,max-page-size=16384
)

add_library(bs_tfc_tdf_cpu SHARED
  "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_cpu_session.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_jni.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_noexcept_rt.cpp"
)
target_include_directories(bs_tfc_tdf_cpu PRIVATE "${CMAKE_CURRENT_LIST_DIR}/src")
if(NOT BS_TFC_TDF_JNI_PREFIX STREQUAL "")
  target_compile_definitions(bs_tfc_tdf_cpu PRIVATE "BS_TFC_TDF_JNI_PREFIX=${BS_TFC_TDF_JNI_PREFIX}")
endif()
target_compile_options(bs_tfc_tdf_cpu PRIVATE -Oz -Wall -Wextra)
target_link_options(bs_tfc_tdf_cpu PRIVATE
  ${BS_TFC_TDF_LINK_FLAGS}
  "-Wl,--version-script=${CMAKE_CURRENT_LIST_DIR}/cmake/bs_tfc_tdf_exports.lds"
  -Wl,-s
)
target_link_libraries(bs_tfc_tdf_cpu PRIVATE
  bs_tfc_tdf_common_compile_opts
  tflite_minimal
  m
  dl
  $<$<BOOL:${ANDROID}>:log>
)

if(BS_TFC_TDF_BUILD_CLI)
  add_executable(bs_tfc_tdf_cli
    "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_cpu_session.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_cli.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/src/bs_tfc_tdf_noexcept_rt.cpp"
  )
  target_include_directories(bs_tfc_tdf_cli PRIVATE "${CMAKE_CURRENT_LIST_DIR}/src")
  target_compile_options(bs_tfc_tdf_cli PRIVATE -Oz -Wall -Wextra)
  target_link_options(bs_tfc_tdf_cli PRIVATE
    ${BS_TFC_TDF_LINK_FLAGS}
    -Wl,-s
  )
  target_link_libraries(bs_tfc_tdf_cli PRIVATE
    bs_tfc_tdf_common_compile_opts
    tflite_minimal
    m
    dl
    $<$<BOOL:${ANDROID}>:log>
  )
endif()
