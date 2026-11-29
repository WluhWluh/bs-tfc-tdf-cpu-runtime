#ifndef BS_TFC_TDF_CPU_SESSION_H_
#define BS_TFC_TDF_CPU_SESSION_H_

#include <cstddef>
#include <memory>
#include <string>

namespace bs_tfc_tdf {

struct SessionConfig {
  static constexpr int kInputCount = 3;
  static constexpr int kOutputCount = 2;
  static constexpr size_t kPackedFloatCount = 1u * 8u * 1024u * 4u;  // 32,768
  static constexpr size_t kEnvFloatCount = 1u * 8u * 128u * 4u;      // 4,096
  static constexpr size_t kVocalFloatCount = 1u * 8u * 1024u * 4u;   // 32,768
  // Flat cache length is read dynamically from input_tensor(2) at Create()
  // time (e.g., 221,184 for causal bs-tfc-tdf L=0; 241,664/262,144/303,104 for L=2/4/8).
  static constexpr size_t kMaxCacheFloatCount = 16u * 1024u * 1024u;  // 64 MiB/slot
  static constexpr int kMinPairCount = 1;
  static constexpr int kMaxPairCount = 24;
};

enum class Fp16Mode {
  kAuto = 0,  // Auto-enable FORCE_FP16 when arm64-v8a native FP16 is supported.
  kOff = 1,   // Force FP32 inference.
  kOn = 2,    // Require native FP16 inference (fail if unsupported).
};

class BsTfcTdfCpuSession {
 public:
  ~BsTfcTdfCpuSession();

  static bool IsNativeFp16Supported();

  static std::unique_ptr<BsTfcTdfCpuSession> Create(
      const char* model_path, int num_threads, std::string* error_out,
      Fp16Mode fp16_mode = Fp16Mode::kAuto);

  bool ConfigurePairCount(int pair_count, std::string* error_out);
  bool RunPair(int pair_index, const float* packed_in, const float* env_in,
               float* vocal_out, std::string* error_out);
  bool ResetPairCache(int pair_index, std::string* error_out);
  void ResetCaches();

  int actual_cpu_threads() const;
  int active_pair_count() const;
  size_t cache_float_count() const;
  int execution_plan_nodes() const;
  bool fully_delegated_xnnpack() const;
  bool fp16_inference_active() const;

 private:
  struct Impl;
  explicit BsTfcTdfCpuSession(std::unique_ptr<Impl> impl);
  std::unique_ptr<Impl> impl_;
};

}  // namespace bs_tfc_tdf

#endif  // BS_TFC_TDF_CPU_SESSION_H_
