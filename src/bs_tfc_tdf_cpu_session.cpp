#include "bs_tfc_tdf_cpu_session.h"

#include <pthread.h>

#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <utility>
#include <vector>

#include "tflite/c/c_api_types.h"
#include "tflite/c/common.h"
#include "tflite/core/api/error_reporter.h"
#include "tflite/core/api/op_resolver.h"
#include "tflite/core/interpreter.h"
#include "tflite/core/interpreter_builder.h"
#include "tflite/core/model_builder.h"
#include "tflite/core/subgraph.h"
#include "tflite/delegates/xnnpack/xnnpack_delegate.h"
#if defined(BS_TFC_TDF_ENABLE_ARM64_FP16)
#include "xnnpack.h"
#endif

namespace bs_tfc_tdf {
namespace {

class CapturingErrorReporter final : public tflite::ErrorReporter {
 public:
  int Report(const char* format, va_list args) override {
    char buf[512];
    va_list copy;
    va_copy(copy, args);
    const int n = std::vsnprintf(buf, sizeof(buf), format, copy);
    va_end(copy);
    if (n > 0) {
      last_error_.assign(buf);
    }
    return n;
  }

  const std::string& last_error() const { return last_error_; }

 private:
  std::string last_error_;
};

TfLiteStatus FailUnimplementedBuiltinInvoke(TfLiteContext* context,
                                          TfLiteNode* node) {
  (void)context;
  (void)node;
  return kTfLiteError;
}

// Metadata-only OpResolver (zero builtin kernels): supplies stub registrations
// so InterpreterBuilder parses builtin codes/params before XNNPACK delegation.
class StubBuiltinOpResolver final : public tflite::OpResolver {
 public:
  const TfLiteRegistration* FindOp(tflite::BuiltinOperator op,
                                   int version) const override {
    if (op == tflite::BuiltinOperator_CUSTOM) {
      return nullptr;
    }
    const int32_t code = static_cast<int32_t>(op);
    pthread_mutex_lock(&mu_);
    for (size_t i = 0; i < count_; ++i) {
      if (regs_[i].builtin_code == code && regs_[i].version == version) {
        const TfLiteRegistration* out = &regs_[i];
        pthread_mutex_unlock(&mu_);
        return out;
      }
    }
    if (count_ >= kMaxRegs) {
      pthread_mutex_unlock(&mu_);
      return nullptr;
    }
    TfLiteRegistration& reg = regs_[count_++];
    std::memset(&reg, 0, sizeof(reg));
    reg.invoke = &FailUnimplementedBuiltinInvoke;
    reg.builtin_code = code;
    reg.version = version;
    const TfLiteRegistration* out = &reg;
    pthread_mutex_unlock(&mu_);
    return out;
  }
  const TfLiteRegistration* FindOp(const char* op,
                                   int version) const override {
    (void)op;
    (void)version;
    return nullptr;
  }

 private:
  static constexpr size_t kMaxRegs = 32;
  mutable pthread_mutex_t mu_ = PTHREAD_MUTEX_INITIALIZER;
  mutable TfLiteRegistration regs_[kMaxRegs]{};
  mutable size_t count_ = 0;
};

std::string IntToStr(int v) {
  char buf[32];
  std::snprintf(buf, sizeof(buf), "%d", v);
  return std::string(buf);
}

size_t TensorElementCount(const TfLiteTensor* t) {
  if (!t || !t->dims || t->dims->size <= 0) return 0;
  size_t n = 1;
  for (int i = 0; i < t->dims->size; ++i) {
    if (t->dims->data[i] <= 0) return 0;
    const size_t d = static_cast<size_t>(t->dims->data[i]);
    if (n > SIZE_MAX / d) return 0;
    n *= d;
  }
  return n;
}

}  // namespace

struct BsTfcTdfCpuSession::Impl {
  struct PairSlot {
    std::vector<float> cache;
    bool primed = false;
  };

  int actual_cpu_threads = 1;
  int execution_plan_nodes = 0;
  size_t cache_float_count = 0;
  bool fully_delegated_xnnpack = false;
  bool fp16_inference_active = false;

  std::unique_ptr<CapturingErrorReporter> error_reporter;
  std::unique_ptr<tflite::FlatBufferModel> model;
  std::unique_ptr<tflite::Interpreter> interpreter;
  TfLiteDelegate* xnnpack_delegate = nullptr;
  std::vector<PairSlot> pair_slots;

  ~Impl() {
    interpreter.reset();
    if (xnnpack_delegate != nullptr) {
      TfLiteXNNPackDelegateDelete(xnnpack_delegate);
      xnnpack_delegate = nullptr;
    }
    model.reset();
  }
};

BsTfcTdfCpuSession::BsTfcTdfCpuSession(std::unique_ptr<Impl> impl)
    : impl_(std::move(impl)) {}

BsTfcTdfCpuSession::~BsTfcTdfCpuSession() = default;

int BsTfcTdfCpuSession::actual_cpu_threads() const {
  return impl_->actual_cpu_threads;
}
int BsTfcTdfCpuSession::active_pair_count() const {
  return static_cast<int>(impl_->pair_slots.size());
}
size_t BsTfcTdfCpuSession::cache_float_count() const {
  return impl_->cache_float_count;
}
int BsTfcTdfCpuSession::execution_plan_nodes() const {
  return impl_->execution_plan_nodes;
}
bool BsTfcTdfCpuSession::fully_delegated_xnnpack() const {
  return impl_->fully_delegated_xnnpack;
}
bool BsTfcTdfCpuSession::fp16_inference_active() const {
  return impl_->fp16_inference_active;
}

bool BsTfcTdfCpuSession::IsNativeFp16Supported() {
#if defined(BS_TFC_TDF_ENABLE_ARM64_FP16)
  return xnn_is_f16_native_supported();
#else
  return false;
#endif
}

std::unique_ptr<BsTfcTdfCpuSession> BsTfcTdfCpuSession::Create(
    const char* model_path, int num_threads, std::string* error_out,
    Fp16Mode fp16_mode) {
  auto fail = [&](const std::string& msg) -> std::unique_ptr<BsTfcTdfCpuSession> {
    if (error_out) *error_out = msg;
    return nullptr;
  };
  if (!model_path || model_path[0] == '\0') {
    return fail("model_path is empty");
  }

  bool use_fp16 = false;
#if defined(BS_TFC_TDF_ENABLE_ARM64_FP16)
  const bool native_fp16 = xnn_is_f16_native_supported();
  if (fp16_mode == Fp16Mode::kOn) {
    if (!native_fp16) {
      return fail(
          "FP16 inference requested but device lacks native ARM64 FP16 "
          "(fphp/asimdhp)");
    }
    use_fp16 = true;
  } else if (fp16_mode == Fp16Mode::kAuto) {
    use_fp16 = native_fp16;
  }
#else
  if (fp16_mode == Fp16Mode::kOn) {
    return fail("FP16 inference requested but this ABI build is FP32-only");
  }
#endif

  auto impl = std::make_unique<Impl>();
  impl->error_reporter = std::make_unique<CapturingErrorReporter>();
  impl->actual_cpu_threads = num_threads < 1 ? 1 : num_threads;
  impl->fp16_inference_active = use_fp16;

  impl->model = tflite::FlatBufferModel::VerifyAndBuildFromFile(
      model_path, /*extra_verifier=*/nullptr, impl->error_reporter.get());
  if (!impl->model) {
    return fail("FlatBufferModel::VerifyAndBuildFromFile failed: " +
                impl->error_reporter->last_error());
  }

  StubBuiltinOpResolver resolver;
  tflite::InterpreterBuilder builder(*impl->model, resolver);
  if (builder(&impl->interpreter) != kTfLiteOk || !impl->interpreter) {
    return fail("InterpreterBuilder failed: " +
                impl->error_reporter->last_error());
  }

  TfLiteXNNPackDelegateOptions opts = TfLiteXNNPackDelegateOptionsDefault();
  opts.num_threads = impl->actual_cpu_threads;
#if defined(BS_TFC_TDF_ENABLE_ARM64_FP16)
  if (use_fp16) {
    opts.flags |= TFLITE_XNNPACK_DELEGATE_FLAG_FORCE_FP16;
  }
#endif
  impl->xnnpack_delegate = TfLiteXNNPackDelegateCreate(&opts);
  if (!impl->xnnpack_delegate) {
    return fail("TfLiteXNNPackDelegateCreate failed");
  }

  if (impl->interpreter->ModifyGraphWithDelegate(impl->xnnpack_delegate) !=
      kTfLiteOk) {
    return fail("ModifyGraphWithDelegate failed: " +
                impl->error_reporter->last_error());
  }

  // Enforce 100% single-partition XNNPACK delegation (zero fallback nodes).
  const auto& plan = impl->interpreter->primary_subgraph().execution_plan();
  impl->execution_plan_nodes = static_cast<int>(plan.size());
  if (plan.size() != 1) {
    return fail("Expected 1 single XNNPACK delegate node, got execution plan size " +
                IntToStr(static_cast<int>(plan.size())));
  }
  const auto* node_and_reg =
      impl->interpreter->primary_subgraph().node_and_registration(plan[0]);
  if (!node_and_reg || !node_and_reg->second.custom_name ||
      std::strstr(node_and_reg->second.custom_name, "XNNPack") == nullptr) {
    return fail("Single execution plan node is not TfLiteXNNPackDelegate");
  }
  impl->fully_delegated_xnnpack = true;

  if (impl->interpreter->AllocateTensors() != kTfLiteOk) {
    return fail("AllocateTensors failed: " +
                impl->error_reporter->last_error());
  }

  if (impl->interpreter->inputs().size() != SessionConfig::kInputCount ||
      impl->interpreter->outputs().size() != SessionConfig::kOutputCount) {
    return fail("Unexpected I/O count");
  }

  const TfLiteTensor* in_cache_t = impl->interpreter->input_tensor(2);
  const size_t cache_floats = TensorElementCount(in_cache_t);
  if (!in_cache_t || in_cache_t->type != kTfLiteFloat32 ||
      cache_floats == 0 ||
      cache_floats > SessionConfig::kMaxCacheFloatCount ||
      in_cache_t->bytes != cache_floats * sizeof(float)) {
    return fail("Input tensor contract mismatch at index 2");
  }

  const size_t expected_in[SessionConfig::kInputCount] = {
      SessionConfig::kPackedFloatCount, SessionConfig::kEnvFloatCount,
      cache_floats};
  for (int i = 0; i < SessionConfig::kInputCount; ++i) {
    const TfLiteTensor* t = impl->interpreter->input_tensor(i);
    if (!t || t->type != kTfLiteFloat32 ||
        TensorElementCount(t) != expected_in[i] ||
        t->bytes != expected_in[i] * sizeof(float)) {
      return fail("Input tensor contract mismatch at index " + IntToStr(i));
    }
  }
  const size_t expected_out[SessionConfig::kOutputCount] = {
      SessionConfig::kVocalFloatCount, cache_floats};
  for (int i = 0; i < SessionConfig::kOutputCount; ++i) {
    const TfLiteTensor* t = impl->interpreter->output_tensor(i);
    if (!t || t->type != kTfLiteFloat32 ||
        TensorElementCount(t) != expected_out[i] ||
        t->bytes != expected_out[i] * sizeof(float)) {
      return fail("Output tensor contract mismatch at index " + IntToStr(i));
    }
  }

  impl->cache_float_count = cache_floats;
  impl->pair_slots.resize(1);
  impl->pair_slots[0].cache.assign(impl->cache_float_count, 0.0f);
  impl->pair_slots[0].primed = false;
  return std::unique_ptr<BsTfcTdfCpuSession>(new BsTfcTdfCpuSession(std::move(impl)));
}

bool BsTfcTdfCpuSession::ConfigurePairCount(int pair_count,
                                           std::string* error_out) {
  if (pair_count < SessionConfig::kMinPairCount ||
      pair_count > SessionConfig::kMaxPairCount) {
    if (error_out) {
      *error_out = "pair_count out of range: " + IntToStr(pair_count);
    }
    return false;
  }
  const int cur = static_cast<int>(impl_->pair_slots.size());
  if (pair_count != cur) {
    impl_->pair_slots.resize(static_cast<size_t>(pair_count));
    for (auto& slot : impl_->pair_slots) {
      if (slot.cache.size() != impl_->cache_float_count) {
        slot.cache.resize(impl_->cache_float_count);
      }
    }
  }
  ResetCaches();
  return true;
}

bool BsTfcTdfCpuSession::RunPair(int pair_index, const float* packed_in,
                              const float* env_in, float* vocal_out,
                              std::string* error_out) {
  if (pair_index < 0 ||
      pair_index >= static_cast<int>(impl_->pair_slots.size())) {
    if (error_out) *error_out = "pair_index out of active range";
    return false;
  }
  if (!packed_in || !env_in || !vocal_out) {
    if (error_out) *error_out = "Null I/O buffer pointer";
    return false;
  }

  float* in_packed = impl_->interpreter->typed_input_tensor<float>(0);
  float* in_env = impl_->interpreter->typed_input_tensor<float>(1);
  float* in_cache = impl_->interpreter->typed_input_tensor<float>(2);
  const float* out_vocal = impl_->interpreter->typed_output_tensor<float>(0);
  const float* out_cache = impl_->interpreter->typed_output_tensor<float>(1);
  if (!in_packed || !in_env || !in_cache || !out_vocal || !out_cache) {
    if (error_out) *error_out = "Null interpreter tensor pointer";
    return false;
  }

  std::memcpy(in_packed, packed_in,
              SessionConfig::kPackedFloatCount * sizeof(float));
  std::memcpy(in_env, env_in, SessionConfig::kEnvFloatCount * sizeof(float));

  const size_t cache_bytes = impl_->cache_float_count * sizeof(float);
  Impl::PairSlot& slot = impl_->pair_slots[static_cast<size_t>(pair_index)];
  if (!slot.primed) {
    std::memset(in_cache, 0, cache_bytes);
    slot.primed = true;
  } else {
    std::memcpy(in_cache, slot.cache.data(), cache_bytes);
  }

  if (impl_->interpreter->Invoke() != kTfLiteOk) {
    if (error_out) {
      *error_out = "Invoke failed: " + impl_->error_reporter->last_error();
    }
    return false;
  }

  std::memcpy(vocal_out, out_vocal,
              SessionConfig::kVocalFloatCount * sizeof(float));
  std::memcpy(slot.cache.data(), out_cache, cache_bytes);
  return true;
}

bool BsTfcTdfCpuSession::ResetPairCache(int pair_index, std::string* error_out) {
  if (pair_index < 0 ||
      pair_index >= static_cast<int>(impl_->pair_slots.size())) {
    if (error_out) *error_out = "pair_index out of active range";
    return false;
  }
  impl_->pair_slots[static_cast<size_t>(pair_index)].primed = false;
  return true;
}

void BsTfcTdfCpuSession::ResetCaches() {
  for (auto& slot : impl_->pair_slots) {
    slot.primed = false;
  }
}

}  // namespace bs_tfc_tdf
