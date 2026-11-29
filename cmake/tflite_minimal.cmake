# Minimal TFLite C++ runtime + XNNPACK delegate source closure for bs-tfc-tdf.
# Explicitly excludes: abseil, ruy, gemmlowp, eigen, c_api (NNAPI), async,
# acceleration/configuration, builtin op kernels (Slice/Concat/etc.), weight_cache.

if(NOT DEFINED TFLITE_ROOT)
  message(FATAL_ERROR "TFLITE_ROOT (parent dir containing tflite/) must be defined")
endif()

set(TFLITE_DIR "${TFLITE_ROOT}/tflite")

set(TFLITE_MINIMAL_SRCS
  # Core interpreter & graph
  "${TFLITE_DIR}/core/interpreter.cc"
  "${TFLITE_DIR}/core/interpreter_builder.cc"
  "${TFLITE_DIR}/core/interpreter_experimental.cc"
  "${TFLITE_DIR}/core/subgraph.cc"
  "${TFLITE_DIR}/core/signature_runner.cc"
  "${TFLITE_DIR}/core/api/flatbuffer_conversions.cc"
  "${TFLITE_DIR}/core/api/op_resolver.cc"
  "${TFLITE_DIR}/core/api/tensor_utils.cc"
  "${TFLITE_DIR}/core/c/common.cc"
  "${TFLITE_DIR}/c/common_internal.cc"
  "${TFLITE_DIR}/core/tools/verifier.cc"
  "${TFLITE_DIR}/core/tools/verifier_internal.cc"

  # Top-level infrastructure
  "${TFLITE_DIR}/arena_planner.cc"
  "${TFLITE_DIR}/array.cc"
  "${TFLITE_DIR}/external_cpu_backend_context.cc"
  "${TFLITE_DIR}/graph_info.cc"
  "${TFLITE_DIR}/logger.cc"
  "${TFLITE_DIR}/minimal_logging.cc"
  "${TFLITE_DIR}/mutable_op_resolver.cc"
  "${TFLITE_DIR}/mutable_op_resolver_utils.cc"
  "${TFLITE_DIR}/simple_memory_arena.cc"
  "${TFLITE_DIR}/stderr_reporter.cc"
  "${TFLITE_DIR}/string_util.cc"
  "${TFLITE_DIR}/tensorflow_profiler_logger_shim.cc"
  "${TFLITE_DIR}/util.cc"

  # Model flatbuffer allocation / mmap loader
  "${TFLITE_DIR}/converter/allocation.cc"
  "${TFLITE_DIR}/converter/mmap_allocation.cc"
  "${TFLITE_DIR}/converter/core/model_builder_base.cc"
  "${TFLITE_DIR}/converter/core/api/error_reporter.cc"
  "${TFLITE_DIR}/converter/schema/schema_utils.cc"

  # Kernel helper & profiling shims (zero builtin op kernels)
  "${TFLITE_DIR}/experimental/resource/resource_variable.cc"
  "${TFLITE_DIR}/kernels/cpu_backend_context.cc"
  "${TFLITE_DIR}/kernels/kernel_util.cc"
  "${TFLITE_DIR}/kernels/internal/quantization_util.cc"
  "${TFLITE_DIR}/kernels/internal/runtime_shape.cc"
  "${TFLITE_DIR}/kernels/internal/tensor_ctypes.cc"
  "${TFLITE_DIR}/profiling/telemetry/telemetry.cc"

  # XNNPACK delegate (no weight_cache, no moe)
  "${TFLITE_DIR}/delegates/xnnpack/quantization_util.cc"
  "${TFLITE_DIR}/delegates/xnnpack/xnnpack_delegate.cc"
)

if(ANDROID)
  list(APPEND TFLITE_MINIMAL_SRCS "${TFLITE_DIR}/minimal_logging_android.cc")
else()
  list(APPEND TFLITE_MINIMAL_SRCS "${TFLITE_DIR}/minimal_logging_default.cc")
endif()

add_library(tflite_minimal STATIC ${TFLITE_MINIMAL_SRCS})

target_include_directories(tflite_minimal SYSTEM PUBLIC
  "${TFLITE_ROOT}"
  "${FLATBUFFERS_INCLUDE_DIR}"
  "${XNNPACK_SOURCE_DIR}/include"
  "${PTHREADPOOL_SOURCE_DIR}/include"
  "${FP16_INCLUDE_DIR}"
)

target_compile_definitions(tflite_minimal PUBLIC
  TFLITE_KERNEL_USE_XNNPACK
  TFLITE_BUILD_WITH_XNNPACK_DELEGATE
  XNNPACK_DELEGATE_USE_LATEST_OPS
  XNNPACK_DELEGATE_ENABLE_SUBGRAPH_RESHAPING
  BS_TFC_TDF_XNNPACK_OPS_ONLY=1
  BS_TFC_TDF_TFLITE_MINIMAL_TRIM=1
  FLATBUFFERS_LOCALE_INDEPENDENT=0
)
if(BS_TFC_TDF_ENABLE_ARM64_FP16)
  target_compile_definitions(tflite_minimal PUBLIC BS_TFC_TDF_ENABLE_ARM64_FP16=1)
endif()

target_compile_options(tflite_minimal PRIVATE
  -Oz
  -Wno-deprecated-declarations
  -Wno-sign-compare
)

target_link_libraries(tflite_minimal
  PRIVATE
    bs_tfc_tdf_common_compile_opts
  PUBLIC
    XNNPACK
    pthreadpool
    cpuinfo
)
