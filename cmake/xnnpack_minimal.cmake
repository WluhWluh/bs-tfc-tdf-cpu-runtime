# Minimal 4-ABI XNNPACK static targets for bs-tfc-tdf minimal runtime.
# Compiles ONLY the exact core files (51/52) and per-ABI microkernels (83/53/59/59)
# extracted by the linker for bs-tfc-tdf (FP32 across all 4 ABIs + minimal ARMv8.2 FP16
# on arm64-v8a). Zero Python/codegen/FetchContent dependencies at configure/build time.

if(NOT DEFINED XNNPACK_SOURCE_DIR)
  message(FATAL_ERROR "XNNPACK_SOURCE_DIR must be defined")
endif()

set(_XNN "${XNNPACK_SOURCE_DIR}")

# Common compile definitions with FP32 across all 4 ABIs + arm64-v8a-only FP16.
add_library(xnnpack_minimal_defs INTERFACE)
target_include_directories(xnnpack_minimal_defs INTERFACE
  "${_XNN}"
  "${_XNN}/include"
  "${_XNN}/src"
  "${FP16_INCLUDE_DIR}"
  "${FXDIV_SOURCE_DIR}/include"
  "${PTHREADPOOL_SOURCE_DIR}/include"
  "${CPUINFO_SOURCE_DIR}/include"
)
target_compile_definitions(xnnpack_minimal_defs INTERFACE
  XNN_ENABLE_ASSEMBLY=1
  XNN_ENABLE_CPUINFO=1
  XNN_ENABLE_KLEIDIAI=0
  XNN_ENABLE_RNDNU16=0
  XNN_ENABLE_SPARSE=0
  XNN_ENABLE_ARM_FP16_VECTOR=$<BOOL:${BS_TFC_TDF_ENABLE_ARM64_FP16}>
  XNN_ENABLE_ARM_FP16_SCALAR=0
  XNN_ENABLE_ARM_BF16=0
  XNN_ENABLE_ARM_DOTPROD=0
  XNN_ENABLE_ARM_I8MM=0
  XNN_ENABLE_ARM_SME=0
  XNN_ENABLE_ARM_SME2=0
  XNN_ENABLE_RISCV_VECTOR=0
  XNN_ENABLE_RISCV_FP16_VECTOR=0
  XNN_ENABLE_VSX=0
  XNN_ENABLE_HVX=0
  XNN_ENABLE_WASMSIMD=0
  XNN_ENABLE_WASMRELAXEDSIMD=0
  XNN_ENABLE_WASMRELAXEDSIMDFP16=0
  XNN_ENABLE_WASM_REVECTORIZE=0
  XNN_ENABLE_SSE=1
  XNN_ENABLE_SSE2=1
  XNN_ENABLE_SSSE3=1
  XNN_ENABLE_SSE41=1
  XNN_ENABLE_AVX=1
  XNN_ENABLE_AVX2=1
  XNN_ENABLE_FMA3=1
  XNN_ENABLE_F16C=0
  XNN_ENABLE_AVXVNNI=0
  XNN_ENABLE_AVXVNNIINT8=0
  XNN_ENABLE_AVX256SKX=0
  XNN_ENABLE_AVX256VNNI=0
  XNN_ENABLE_AVX256VNNIGFNI=0
  XNN_ENABLE_AVX512F=0
  XNN_ENABLE_AVX512SKX=0
  XNN_ENABLE_AVX512VBMI=0
  XNN_ENABLE_AVX512VNNI=0
  XNN_ENABLE_AVX512VNNIGFNI=0
  XNN_ENABLE_AVX512AMX=0
  XNN_ENABLE_AVX512FP16=0
  XNN_ENABLE_AVX512BF16=0
  XNN_LOG_LEVEL=0
  BS_TFC_TDF_XNNPACK_TRIM_OPS=1
  BS_TFC_TDF_XNNPACK_TRIM_CONFIGS=1
  BS_TFC_TDF_XNNPACK_TRIM_OPERATOR_RUN=1
)
if(BS_TFC_TDF_ENABLE_ARM64_FP16)
  target_compile_definitions(xnnpack_minimal_defs INTERFACE BS_TFC_TDF_ENABLE_ARM64_FP16=1)
endif()

# ---------------------------------------------------------------------------
# 1. XNNPACK core (control/setup/operators/subgraph/configs compiled at -Oz)
# ---------------------------------------------------------------------------
set(BS_TFC_TDF_XNNPACK_CORE_SRCS
  "${_XNN}/src/allocator.c"
  "${_XNN}/src/cache.c"
  "${_XNN}/src/configs/binary-elementwise-config.c"
  "${_XNN}/src/configs/gemm-config.c"
  "${_XNN}/src/configs/hardware-config.c"
  "${_XNN}/src/configs/transpose-config.c"
  "${_XNN}/src/configs/unary-elementwise-config.c"
  "${_XNN}/src/configs/xx-fill-config.c"
  "${_XNN}/src/configs/xx-pad-config.c"
  "${_XNN}/src/datatype.c"
  "${_XNN}/src/enums/microkernel-type.c"
  "${_XNN}/src/enums/operator-type.c"
  "${_XNN}/src/init.c"
  "${_XNN}/src/log.c"
  "${_XNN}/src/memory-planner.c"
  "${_XNN}/src/memory.c"
  "${_XNN}/src/microkernel-utils.c"
  "${_XNN}/src/microparams-init.c"
  "${_XNN}/src/mutex.c"
  "${_XNN}/src/normalization.c"
  "${_XNN}/src/operator-delete.c"
  "${_XNN}/src/operator-run.c"
  "${_XNN}/src/operator-utils.c"
  "${_XNN}/src/operators/binary-elementwise-nd.c"
  "${_XNN}/src/operators/constant-pad-nd.c"
  "${_XNN}/src/operators/convolution-nhwc.c"
  "${_XNN}/src/operators/fingerprint_cache.c"
  "${_XNN}/src/operators/fingerprint_id.c"
  "${_XNN}/src/operators/fully-connected-nc.c"
  "${_XNN}/src/operators/slice-nd.c"
  "${_XNN}/src/operators/transpose-nd.c"
  "${_XNN}/src/operators/unary-elementwise-nc.c"
  "${_XNN}/src/params.c"
  "${_XNN}/src/reference/binary-elementwise.cc"
  "${_XNN}/src/reference/packing.cc"
  "${_XNN}/src/runtime.c"
  "${_XNN}/src/subgraph.c"
  "${_XNN}/src/subgraph/binary.c"
  "${_XNN}/src/subgraph/concatenate.c"
  "${_XNN}/src/subgraph/convolution-2d.c"
  "${_XNN}/src/subgraph/copy.c"
  "${_XNN}/src/subgraph/fully-connected.c"
  "${_XNN}/src/subgraph/reshape-helpers.c"
  "${_XNN}/src/subgraph/rewrites/cvt_to_fp32.cc"
  "${_XNN}/src/subgraph/static-constant-pad.c"
  "${_XNN}/src/subgraph/static-slice.c"
  "${_XNN}/src/subgraph/static-transpose.c"
  "${_XNN}/src/subgraph/validation.c"
  "${_XNN}/src/tensor.c"
  "${_XNN}/src/xnnpack/init-once.c"
)
if(BS_TFC_TDF_ENABLE_ARM64_FP16)
  list(APPEND BS_TFC_TDF_XNNPACK_CORE_SRCS "${_XNN}/src/subgraph/unary.c")
endif()

add_library(xnnpack_core_min STATIC ${BS_TFC_TDF_XNNPACK_CORE_SRCS})
target_compile_options(xnnpack_core_min PRIVATE -Oz)
target_link_libraries(xnnpack_core_min PRIVATE bs_tfc_tdf_common_compile_opts xnnpack_minimal_defs)

# Hotpath indirection table builder kept at -O2
add_library(xnnpack_indirection_min STATIC "${_XNN}/src/indirection.c")
target_compile_options(xnnpack_indirection_min PRIVATE -O2)
target_link_libraries(xnnpack_indirection_min PRIVATE bs_tfc_tdf_common_compile_opts xnnpack_minimal_defs)

# ---------------------------------------------------------------------------
# 2. Per-ABI hotpath microkernels (compiled at -O2 with exact ISA flags)
# ---------------------------------------------------------------------------
set(BS_TFC_TDF_XNNPACK_UK_SRCS "")

if(ANDROID_ABI STREQUAL "arm64-v8a")
  set(_UK_BASE
    "${_XNN}/src/f16-f32-vcvt/gen/f16-f32-vcvt-neonfp16-u16.c"
    "${_XNN}/src/f32-f16-vcvt/gen/f32-f16-vcvt-neonfp16-u16.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x16-minmax-aarch64-neonfma-lane-ld128.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x16-minmax-aarch64-neonfma-lane-ld128.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x16-minmax-aarch64-neonfma-lane-ld128.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x16-minmax-aarch64-neonfma-lane-ld128.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8-minmax-aarch64-neonfma-lane-ld128.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8s4-minmax-neonfma.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-neon-u8.c"
    "${_XNN}/src/x16-packw/gen/x16-packw-x16-gemm-gio-scalar.c"
    "${_XNN}/src/x16-packw/gen/x16-packw-x16-gemm-goi-neon-ld4lane-u8-prfm.c"
    "${_XNN}/src/x16-transposec/gen/x16-transposec-8x8-reuse-dec-zip-neon.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-gio-neon-u2.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x16-gemm-goi-neon-ld4lane-u4-prfm.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x2-gemm-goi-neon-ld2lane-u2-prfm.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8-gemm-goi-neon-ld4lane-u4-prfm.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8s4-gemm-goi-neon-ld4lane-u4-prfm.c"
    "${_XNN}/src/x32-transposec/x32-transposec-4x4-aarch64-neon-tbl128.c"
    "${_XNN}/src/xx-copy/xx-copy-scalar-memcpy.c"
    "${_XNN}/src/xx-fill/xx-fill-neon-u64.c"
    "${_XNN}/src/xx-pad/xx-pad-p16-neon-u16.c"
    "${_XNN}/src/xx-transposev/xx-transposev-1x1-scalar-memcpy.c"
  )
  set(_UK_FP16ARITH
    "${_XNN}/src/f16-vbinary/gen/f16-vadd-neonfp16arith-u16.c"
    "${_XNN}/src/f16-vbinary/gen/f16-vaddc-neonfp16arith-u16.c"
    "${_XNN}/src/f16-vbinary/gen/f16-vmul-neonfp16arith-u16.c"
    "${_XNN}/src/f16-vbinary/gen/f16-vmulc-neonfp16arith-u16.c"
  )
  set(_UK_ASM
    "${_XNN}/src/f16-gemm/gen/f16-gemm-1x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f16-gemm/gen/f16-gemm-4x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f16-gemm/gen/f16-gemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a55.S"
    "${_XNN}/src/f16-gemm/gen/f16-gemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a55r0.S"
    "${_XNN}/src/f16-gemm/gen/f16-gemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a75.S"
    "${_XNN}/src/f16-gemm/gen/f16-gemm-6x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f16-igemm/f16-igemm-1x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f16-igemm/f16-igemm-4x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f16-igemm/f16-igemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a55.S"
    "${_XNN}/src/f16-igemm/f16-igemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a55r0.S"
    "${_XNN}/src/f16-igemm/f16-igemm-6x16-minmax-asm-aarch64-neonfp16arith-cortex-a75.S"
    "${_XNN}/src/f16-igemm/f16-igemm-6x16-minmax-asm-aarch64-neonfp16arith-ld64.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch64-neonfma-cortex-a75.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch64-neonfma-ld128-2.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x2-minmax-asm-aarch64-neonfma-ld128.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-cortex-a55.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-cortex-a75.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch64-neonfma-ld128-2.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8-minmax-asm-aarch64-neonfma-cortex-a55.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8-minmax-asm-aarch64-neonfma-cortex-a73.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-6x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-7x8-minmax-asm-aarch64-neonfma-ld128-2.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-8x8-minmax-asm-aarch64-neonfma-ld128-2.S"
    "${_XNN}/src/f32-igemm/f32-igemm-4x8-minmax-asm-aarch64-neonfma-cortex-a55.S"
    "${_XNN}/src/f32-igemm/f32-igemm-6x8-minmax-asm-aarch64-neonfma-cortex-a55.S"
    "${_XNN}/src/f32-igemm/f32-igemm-6x8-minmax-asm-aarch64-neonfma-cortex-a73.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch64-neonfma-cortex-a75.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch64-neonfma-ld64.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x2-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch64-neonfma-cortex-a75.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch64-neonfma-ld128.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8-minmax-asm-aarch64-neonfma-cortex-a53-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8-minmax-asm-aarch64-neonfma-cortex-a53.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8-minmax-asm-aarch64-neonfma-cortex-a75-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-6x8-minmax-asm-aarch64-neonfma-ld128.S"
  )
  set_property(SOURCE ${_UK_FP16ARITH} APPEND_STRING PROPERTY COMPILE_FLAGS " -march=armv8.2-a+fp16")
  set_property(SOURCE ${_UK_ASM} APPEND_STRING PROPERTY COMPILE_FLAGS " -march=armv8.2-a+fp16+dotprod")
  set(BS_TFC_TDF_XNNPACK_UK_SRCS ${_UK_BASE} ${_UK_FP16ARITH} ${_UK_ASM})

elseif(ANDROID_ABI STREQUAL "armeabi-v7a")
  set(_UK_SCALAR
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x4-minmax-scalar.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x4-scalar.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x2-minmax-scalar.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x2-scalar.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x4-minmax-scalar.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x4-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x4-minmax-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x4-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x2-minmax-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x2-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x4-minmax-scalar.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x4-scalar.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-scalar-u8.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x2-gemm-gio-scalar.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x2-gemm-goi-scalar-float-u4.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x4-gemm-gio-scalar.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x4-gemm-goi-scalar-float-u4.c"
    "${_XNN}/src/x32-transposec/gen/x32-transposec-2x4-scalar-int.c"
    "${_XNN}/src/xx-copy/xx-copy-scalar-memcpy.c"
    "${_XNN}/src/xx-fill/xx-fill-scalar-u16.c"
    "${_XNN}/src/xx-pad/xx-pad-p4-scalar-u16.c"
    "${_XNN}/src/xx-transposev/xx-transposev-1x1-scalar-memcpy.c"
  )
  set(_UK_NEON
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x2-minmax-neon-lane-ld64.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x2-minmax-neon-lane-ld64.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-neon-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-neon-u8.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-gio-neon-u2.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x2-gemm-goi-neon-ld2lane-u2-prfm.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8-gemm-goi-neon-ld4lane-u4-prfm.c"
    "${_XNN}/src/x32-transposec/gen/x32-transposec-4x4-reuse-dec-zip-neon.c"
    "${_XNN}/src/xx-fill/xx-fill-neon-u64.c"
    "${_XNN}/src/xx-pad/xx-pad-p16-neon-u16.c"
  )
  set(_UK_ASM
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch32-neon-cortex-a53-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-asm-aarch32-neon-cortex-a53.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a53-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a53.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a55.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a7.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a75-prfm.S"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-asm-aarch32-neon-cortex-a75.S"
    "${_XNN}/src/f32-igemm/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a55.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch32-neon-cortex-a53-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-asm-aarch32-neon-cortex-a53.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a53-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a53.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a7.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a75-prfm.S"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-asm-aarch32-neon-cortex-a75.S"
  )
  set_property(SOURCE ${_UK_SCALAR} APPEND_STRING PROPERTY COMPILE_FLAGS " -marm")
  set_property(SOURCE ${_UK_NEON} APPEND_STRING PROPERTY COMPILE_FLAGS " -marm -march=armv7-a -mfpu=neon")
  set_property(SOURCE ${_UK_ASM} APPEND_STRING PROPERTY COMPILE_FLAGS " -marm -march=armv8.2-a+dotprod+fp16 -mfpu=neon-fp-armv8")
  set(BS_TFC_TDF_XNNPACK_UK_SRCS ${_UK_SCALAR} ${_UK_NEON} ${_UK_ASM})

elseif(ANDROID_ABI STREQUAL "x86" OR ANDROID_ABI STREQUAL "x86_64")
  set(_UK_BASE
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-scalar-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-scalar-u8.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x16-gemm-gio-scalar.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8-gemm-gio-scalar.c"
    "${_XNN}/src/x32-transposec/gen/x32-transposec-2x4-scalar-int.c"
    "${_XNN}/src/xx-copy/xx-copy-scalar-memcpy.c"
    "${_XNN}/src/xx-fill/xx-fill-scalar-u16.c"
    "${_XNN}/src/xx-pad/xx-pad-p4-scalar-u16.c"
    "${_XNN}/src/xx-transposev/xx-transposev-1x1-scalar-memcpy.c"
  )
  set(_UK_SSE
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-sse-load1.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x2c4-minmax-sse.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-sse-load1.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-sse-load1.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x2c4-minmax-sse.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-sse-load1.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-sse-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-sse-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-sse-u8.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-sse-u8.c"
    "${_XNN}/src/x32-transposec/x32-transposec-4x4-sse.c"
  )
  set(_UK_SSE2
    "${_XNN}/src/x32-packw/gen/x32-packw-x2c4-gemm-goi-sse2-u4.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8-gemm-goi-sse2-u4.c"
    "${_XNN}/src/xx-fill/xx-fill-sse2-u64.c"
    "${_XNN}/src/xx-pad/xx-pad-p16-sse2-u16.c"
  )
  set(_UK_AVX
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x16-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-5x16-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-5x8-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x16-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-5x16-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-5x8-minmax-avx-broadcast.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vadd-avx-u16.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vaddc-avx-u16.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmul-avx-u16.c"
    "${_XNN}/src/f32-vbinary/gen/f32-vmulc-avx-u16.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x16-gemm-goi-avx-u4.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x16s4-gemm-goi-avx-u4.c"
    "${_XNN}/src/x32-packw/gen/x32-packw-x8-gemm-goi-avx-u4.c"
    "${_XNN}/src/x32-transposec/gen/x32-transposec-8x8-reuse-multi-avx.c"
  )
  set(_UK_FMA3
    "${_XNN}/src/f32-gemm/gen/f32-gemm-10x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x16s4-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-1x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x16s4-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-4x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-gemm/gen/f32-gemm-5x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-10x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x16-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x16s4-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-1x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x16s4-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-4x8-minmax-fma3-broadcast.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-5x16-minmax-fma3-broadcast-prfm.c"
    "${_XNN}/src/f32-igemm/gen/f32-igemm-5x8-minmax-fma3-broadcast.c"
  )
  if(ANDROID_ABI STREQUAL "x86")
    list(APPEND _UK_FMA3
      "${_XNN}/src/f32-gemm/gen/f32-gemm-1x16-minmax-fma3-broadcast.c"
      "${_XNN}/src/f32-gemm/gen/f32-gemm-2x16-minmax-fma3-broadcast.c"
      "${_XNN}/src/f32-gemm/gen/f32-gemm-5x16-minmax-fma3-broadcast.c"
    )
  else()
    list(APPEND _UK_BASE
      "${_XNN}/src/f32-gemm/gen/f32-gemm-1x16-minmax-asm-amd64-fma3-broadcast.S"
      "${_XNN}/src/f32-gemm/gen/f32-gemm-2x16-minmax-asm-amd64-fma3-broadcast.S"
      "${_XNN}/src/f32-gemm/gen/f32-gemm-6x16-minmax-asm-amd64-fma3-broadcast.S"
    )
  endif()
  set_property(SOURCE ${_UK_SSE} APPEND_STRING PROPERTY COMPILE_FLAGS " -msse -mno-sse2")
  set_property(SOURCE ${_UK_SSE2} APPEND_STRING PROPERTY COMPILE_FLAGS " -msse2 -mno-sse3")
  set_property(SOURCE ${_UK_AVX} APPEND_STRING PROPERTY COMPILE_FLAGS " -mavx -mno-avx2 -mno-fma -mno-f16c")
  set_property(SOURCE ${_UK_FMA3} APPEND_STRING PROPERTY COMPILE_FLAGS " -mf16c -mfma -mno-avx2")
  set(BS_TFC_TDF_XNNPACK_UK_SRCS ${_UK_BASE} ${_UK_SSE} ${_UK_SSE2} ${_UK_AVX} ${_UK_FMA3})

else()
  message(FATAL_ERROR "Unsupported ANDROID_ABI for xnnpack_minimal: ${ANDROID_ABI}")
endif()

add_library(xnnpack_uk_min STATIC ${BS_TFC_TDF_XNNPACK_UK_SRCS})
target_compile_options(xnnpack_uk_min PRIVATE
  $<$<COMPILE_LANGUAGE:C,CXX>:-O2>
  $<$<COMPILE_LANGUAGE:C,CXX>:-fno-math-errno>
)
if(ANDROID_ABI STREQUAL "x86" OR ANDROID_ABI STREQUAL "x86_64")
  target_compile_options(xnnpack_uk_min PRIVATE
    $<$<COMPILE_LANGUAGE:C,CXX>:-mstack-alignment=64>
    $<$<COMPILE_LANGUAGE:C,CXX>:-fomit-frame-pointer>
    $<$<COMPILE_LANGUAGE:C,CXX>:-mstackrealign>
  )
endif()
target_link_libraries(xnnpack_uk_min PRIVATE bs_tfc_tdf_common_compile_opts xnnpack_minimal_defs)

# Public aggregate target matching upstream target name `XNNPACK`.
add_library(XNNPACK INTERFACE)
target_include_directories(XNNPACK INTERFACE "${_XNN}/include")
target_link_libraries(XNNPACK INTERFACE
  xnnpack_core_min
  xnnpack_indirection_min
  xnnpack_uk_min
  pthreadpool
  cpuinfo
  m
)
