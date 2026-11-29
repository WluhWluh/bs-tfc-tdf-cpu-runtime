# Minimal Android-only pthreadpool static target for bs-tfc-tdf minimal runtime.
# Includes TTAS wait fix in src/pthreads.c (prevents LL/SC livelock on armeabi-v7a).

if(NOT DEFINED PTHREADPOOL_SOURCE_DIR)
  message(FATAL_ERROR "PTHREADPOOL_SOURCE_DIR must be defined")
endif()
if(NOT DEFINED FXDIV_SOURCE_DIR)
  message(FATAL_ERROR "FXDIV_SOURCE_DIR must be defined")
endif()

set(BS_TFC_TDF_PTHREADPOOL_SRCS
  "${PTHREADPOOL_SOURCE_DIR}/src/memory.c"
  "${PTHREADPOOL_SOURCE_DIR}/src/portable-api.c"
  "${PTHREADPOOL_SOURCE_DIR}/src/pthreads.c"
)

set(BS_TFC_TDF_PTHREADPOOL_USE_FASTPATH 0)
if(ANDROID_ABI STREQUAL "x86" OR ANDROID_ABI STREQUAL "x86_64")
  set(BS_TFC_TDF_PTHREADPOOL_USE_FASTPATH 1)
  list(APPEND BS_TFC_TDF_PTHREADPOOL_SRCS "${PTHREADPOOL_SOURCE_DIR}/src/fastpath.c")
endif()

add_library(pthreadpool STATIC ${BS_TFC_TDF_PTHREADPOOL_SRCS})
target_include_directories(pthreadpool
  PUBLIC
    "${PTHREADPOOL_SOURCE_DIR}/include"
  PRIVATE
    "${PTHREADPOOL_SOURCE_DIR}/src"
    "${FXDIV_SOURCE_DIR}/include"
)
target_compile_definitions(pthreadpool
  PUBLIC
    PTHREADPOOL_NO_DEPRECATED_API=1
  PRIVATE
    FXDIV_USE_INLINE_ASSEMBLY=0
    PTHREADPOOL_USE_FASTPATH=${BS_TFC_TDF_PTHREADPOOL_USE_FASTPATH}
)
target_compile_options(pthreadpool PRIVATE -Oz)
target_link_libraries(pthreadpool PRIVATE bs_tfc_tdf_common_compile_opts)
