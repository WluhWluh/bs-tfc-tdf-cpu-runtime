# Minimal Android-only cpuinfo static target for bs-tfc-tdf minimal runtime.
# Eliminates Windows/macOS/iOS/FreeBSD/test/tool sources and upstream CMake boilerplate.

if(NOT DEFINED CPUINFO_SOURCE_DIR)
  message(FATAL_ERROR "CPUINFO_SOURCE_DIR must be defined")
endif()

set(BS_TFC_TDF_CPUINFO_SRCS
  "${CPUINFO_SOURCE_DIR}/src/api.c"
  "${CPUINFO_SOURCE_DIR}/src/cache.c"
  "${CPUINFO_SOURCE_DIR}/src/init.c"
  "${CPUINFO_SOURCE_DIR}/src/log.c"
  "${CPUINFO_SOURCE_DIR}/src/linux/cpulist.c"
  "${CPUINFO_SOURCE_DIR}/src/linux/multiline.c"
  "${CPUINFO_SOURCE_DIR}/src/linux/processors.c"
  "${CPUINFO_SOURCE_DIR}/src/linux/smallfile.c"
)

if(ANDROID_ABI STREQUAL "arm64-v8a" OR ANDROID_ABI STREQUAL "armeabi-v7a")
  list(APPEND BS_TFC_TDF_CPUINFO_SRCS
    "${CPUINFO_SOURCE_DIR}/src/arm/android/properties.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/cache.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/chipset.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/clusters.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/cpuinfo.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/hwcap.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/init.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/linux/midr.c"
    "${CPUINFO_SOURCE_DIR}/src/arm/uarch.c"
  )
  if(ANDROID_ABI STREQUAL "arm64-v8a")
    list(APPEND BS_TFC_TDF_CPUINFO_SRCS "${CPUINFO_SOURCE_DIR}/src/arm/linux/aarch64-isa.c")
  else()
    list(APPEND BS_TFC_TDF_CPUINFO_SRCS "${CPUINFO_SOURCE_DIR}/src/arm/linux/aarch32-isa.c")
  endif()
elseif(ANDROID_ABI STREQUAL "x86" OR ANDROID_ABI STREQUAL "x86_64")
  list(APPEND BS_TFC_TDF_CPUINFO_SRCS
    "${CPUINFO_SOURCE_DIR}/src/x86/cache/descriptor.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/cache/deterministic.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/cache/init.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/info.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/init.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/isa.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/linux/cpuinfo.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/linux/init.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/name.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/topology.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/uarch.c"
    "${CPUINFO_SOURCE_DIR}/src/x86/vendor.c"
  )
else()
  message(FATAL_ERROR "Unsupported ANDROID_ABI for cpuinfo_minimal: ${ANDROID_ABI}")
endif()

add_library(cpuinfo STATIC ${BS_TFC_TDF_CPUINFO_SRCS})
target_include_directories(cpuinfo
  PUBLIC
    "${CPUINFO_SOURCE_DIR}/include"
  PRIVATE
    "${CPUINFO_SOURCE_DIR}/src"
)
target_compile_definitions(cpuinfo PRIVATE
  CPUINFO_LOG_LEVEL=2
  CPUINFO_LOG_TO_STDIO=0
  BS_TFC_TDF_CPUINFO_TRIM_CHIPSET=1
  _GNU_SOURCE=1
)
target_compile_options(cpuinfo PRIVATE -Oz)
target_link_libraries(cpuinfo PRIVATE bs_tfc_tdf_common_compile_opts $<$<BOOL:${ANDROID}>:log>)
