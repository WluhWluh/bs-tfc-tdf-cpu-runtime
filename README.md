# bs-tfc-tdf-cpu-runtime

Self-contained, single-layer minimal **LiteRT/TFLite (`v2.3.2`) + XNNPACK** CPU inference runtime for causal `bs-tfc-tdf` music source separation (`libbs_tfc_tdf_cpu.so`).

## Key Characteristics

- **Fully offline, single-layer CMake (`>= 3.22.1`)**: zero nested Git submodules, zero `FetchContent`, zero Python/codegen steps, and zero network access at configure or build time.
- **Minimal source closure**: vendors only the exact 4-ABI source/header closure (`659` pure text files, `~10.0 MiB` raw / `~1.3 MiB` shallow git pack) with zero prebuilt binaries or model weights.
- **All 4 Android ABIs (`android-26+`)**:
  - `arm64-v8a`: FP32 + minimal ARMv8.2 FP16 (`vfmaq_f16`) with automatic runtime hardware detection (`xnn_is_f16_native_supported()`), transparently falling back to FP32 on ARMv8.0-only CPUs.
  - `armeabi-v7a`, `x86`, `x86_64`: FP32-only, including the `pthreadpool` TTAS wait fix for 32-bit ARM LL/SC contention and full x86 scalar/SSE/SSE2/AVX/FMA3 microkernel dispatch.
- **Strict ELF & ABI hygiene**:
  - Exports only `JNI_OnLoad` + 7 `BsTfcTdfNativeSessionJni` methods (`VERS_1.0`, configurable via `BS_TFC_TDF_JNI_PREFIX`).
  - `PT_LOAD` aligned to `16 KiB` (`-Wl,-z,max-page-size=16384`), 4 KiB `GNU_RELRO` safe, zero `TEXTREL`, `DT_NEEDED = [libm.so, libdl.so, liblog.so, libc.so]`.
  - Scoped target compile options (`bs_tfc_tdf_common_compile_opts`); safe to include via `add_subdirectory()` without mutating parent `CMAKE_*_FLAGS`.
- **Reproducible builds**: deterministic archives (`ar qcD`), `-Wl,--build-id=none`, and automatic `-ffile-prefix-map` for both source and binary directories.

## Supported Model Contract

- Single-partition XNNPACK CPU delegation (`execution_plan().size() == 1`, zero builtin CPU fallback kernels).
- Whitelisted TFLite ops (`9` ops): `ADD`, `CONCATENATION` (`<= 5` inputs), `CONV_2D` (`groups=1`, fused `NONE`/`RELU`/`RELU6`), `DEQUANTIZE` (FP16 weights), `MUL`, `PAD`, `RESHAPE`, `SLICE`, `TRANSPOSE`.
- Streaming `FLOAT32` I/O (`1..24` independent channel-pair cache slots):
  - Inputs: `packed [1, 8, 1024, 4]`, `env [1, 8, 128, 4]`, `cache [1, N]` (`N` read dynamically from `input_tensor(2)`, e.g. `221,184` for `L=0` or `241,664`/`262,144`/`303,104` for lookahead `L=2/4/8`).
  - Outputs: `vocal [1, 8, 1024, 4]`, `cache [1, N]` (validated to match `input_tensor(2)`).

## Recommended Default CPU Thread Policy

With the 32-bit ARM `pthreadpool` TTAS wait fix built in, all 4 ABIs (including `armeabi-v7a`) share a single topology-safe formula leaving 1 core free for audio/OS threads and capping at 4 performance cores:

```kotlin
fun recommendedCpuThreads(availableProcessors: Int): Int =
    (availableProcessors.coerceAtLeast(1) - 1).coerceIn(1, 4)
```

## Verified Artifact Footprint (`NDK r30 LTS 30.0.16248370`, `android-26`)

| ABI | `libbs_tfc_tdf_cpu.so` (Raw) | `gzip -9` | Runtime Mode | Reproducible / ELF Hygiene |
|---|---:|---:|---|---|
| `arm64-v8a` | `398,720 B` | `197,886 B` (`193.2 KiB`) | FP32 + auto ARMv8.2 FP16 | `match=True`, `16 KiB` align, `8` JNI exports |
| `armeabi-v7a` | `266,264 B` | `160,006 B` (`156.3 KiB`) | FP32 (+ 32-bit ARM TTAS fix) | `match=True`, `16 KiB` align, `8` JNI exports |
| `x86` | `377,556 B` | `195,405 B` (`190.8 KiB`) | FP32 (SSE/SSE2/AVX/FMA3) | `match=True`, `16 KiB` align, `8` JNI exports |
| `x86_64` | `375,344 B` | `187,724 B` (`183.3 KiB`) | FP32 (SSE/SSE2/AVX/FMA3) | `match=True`, `16 KiB` align, `8` JNI exports |
| **4-ABI Total** | `1,417,884 B` | **`741,021 B` (`723.7 KiB`)** | All 4 ABIs verified on-device | Compatible with NDK `r25b` / `r27c` / `r28c` / `r30` & `CMake >= 3.22.1` |

## Gradle (`externalNativeBuild`) Integration

Add this repository as a single submodule (e.g., `native/bs-tfc-tdf-cpu-runtime`) and include it from your module's `CMakeLists.txt` (or point `externalNativeBuild.cmake.path` directly at this repository's `CMakeLists.txt`):

```cmake
# App module CMakeLists.txt (optional thin wrapper)
cmake_minimum_required(VERSION 3.22.1)
project(app_native LANGUAGES C CXX ASM)

# BS_TFC_TDF_BUILD_CLI automatically defaults to OFF under add_subdirectory()
add_subdirectory(native/bs-tfc-tdf-cpu-runtime bs_tfc_tdf_runtime_build)
```

```kotlin
// app/build.gradle.kts
android {
    // Verified across 4 NDK generations (r25b, r27c LTS, r28c, r30 LTS).
    // Align with F-Droid fdroiddata cached LTS NDKs:
    //   - "30.0.16248370" (NDK r30, 2026 LTS)
    //   - "27.2.12479018" (NDK r27c, 2024 LTS)
    //   - "28.2.13676358" (NDK r28c, AGP 9.5 default)
    ndkVersion = "30.0.16248370"

    defaultConfig {
        externalNativeBuild {
            cmake {
                arguments(
                    "-DANDROID_STL=c++_static",
                    "-DBS_TFC_TDF_BUILD_CLI=OFF"
                )
                targets("bs_tfc_tdf_cpu")
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt") // or file("../native/bs-tfc-tdf-cpu-runtime/CMakeLists.txt")
            version = "3.22.1" // lenient minimum; any installed CMake >= 3.22.1 works
        }
    }
}
```

To bind the JNI functions to a custom Java/Kotlin package/class name, pass `-DBS_TFC_TDF_JNI_PREFIX=Java_com_example_MyNativeSessionJni` via CMake arguments.

## F-Droid (`fdroiddata`) Alignment

```yaml
Submodules: true
Builds:
  - versionName: ...
    versionCode: ...
    commit: ...
    ndk: 30.0.16248370   # match android.ndkVersion (or 27.2.12479018 / 28.2.13676358)
```

## Standalone Offline Build

```bash
cmake -G Ninja -S . -B build-arm64-v8a \
  -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-26 \
  -DANDROID_STL=c++_static \
  -DCMAKE_BUILD_TYPE=Release
cmake --build build-arm64-v8a --target bs_tfc_tdf_cpu bs_tfc_tdf_cli
```

## Upstream Provenance & Licensing

- Wrapper CMake, C++/JNI runtime glue, and patches in this repository are licensed under the **Apache License 2.0** (see `LICENSE`).
- All 7 vendored upstream components, exact commit/tag pins, archive SHA-256 digests, and per-file SHA-256 checksums are recorded in `UPSTREAM_MANIFEST.json`, with original upstream license texts in `THIRD_PARTY_LICENSES/` and 1-to-1 verifiable diffs in `patches/`:
  - `patches/01-pthreadpool-ttas-wait.patch` (`pthreadpool`)
  - `patches/02-cpuinfo-trim-chipset.patch` (`cpuinfo`)
  - `patches/03-tflite-minimal-runtime.patch` (`litert_tflite`)
  - `patches/04-xnnpack-minimal-ops.patch` (`XNNPACK`)
