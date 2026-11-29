#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "bs_tfc_tdf_cpu_session.h"

namespace {
using bs_tfc_tdf::BsTfcTdfCpuSession;
using bs_tfc_tdf::Fp16Mode;
using bs_tfc_tdf::SessionConfig;

bool ReadFloats(const std::string& path, size_t count, std::vector<float>* out) {
  std::FILE* fp = std::fopen(path.c_str(), "rb");
  if (!fp) return false;
  out->resize(count);
  const size_t n = std::fread(out->data(), sizeof(float), count, fp);
  std::fclose(fp);
  return n == count;
}

bool WriteFloats(const std::string& path, const std::vector<float>& data) {
  std::FILE* fp = std::fopen(path.c_str(), "wb");
  if (!fp) return false;
  const size_t n = std::fwrite(data.data(), sizeof(float), data.size(), fp);
  const int rc = std::fclose(fp);
  return n == data.size() && rc == 0;
}
}  // namespace

int main(int argc, char** argv) {
  if (argc < 2) {
    std::fprintf(
        stderr,
        "Usage: %s <model.tflite> [threads=4] [blocks=16] [dump_dir|-] "
        "[fp16=auto|off|on]\n",
        argv[0]);
    return 2;
  }
  const char* model_path = argv[1];
  const int threads = argc >= 3 ? std::atoi(argv[2]) : 4;
  const int blocks = argc >= 4 ? std::atoi(argv[3]) : 16;
  const std::string dump_dir =
      (argc >= 5 && std::strcmp(argv[4], "-") != 0) ? argv[4] : "";
  Fp16Mode fp16_mode = Fp16Mode::kAuto;
  if (argc >= 6) {
    if (std::strcmp(argv[5], "auto") == 0) {
      fp16_mode = Fp16Mode::kAuto;
    } else if (std::strcmp(argv[5], "off") == 0) {
      fp16_mode = Fp16Mode::kOff;
    } else if (std::strcmp(argv[5], "on") == 0) {
      fp16_mode = Fp16Mode::kOn;
    } else {
      std::fprintf(stderr, "Invalid fp16 mode '%s' (expected auto|off|on)\n",
                   argv[5]);
      return 2;
    }
  }

  std::string err;
  const auto t0 = std::chrono::steady_clock::now();
  auto session = BsTfcTdfCpuSession::Create(model_path, threads, &err, fp16_mode);
  const auto t1 = std::chrono::steady_clock::now();
  if (!session) {
    std::fprintf(stderr, "CREATE_FAILED: %s\n", err.c_str());
    return 1;
  }
  const double create_ms =
      std::chrono::duration<double, std::milli>(t1 - t0).count();

  if (!session->ConfigurePairCount(2, &err)) {
    std::fprintf(stderr, "CONFIG_PAIR_FAILED: %s\n", err.c_str());
    return 1;
  }

  std::vector<float> packed(SessionConfig::kPackedFloatCount, 0.0f);
  std::vector<float> env(SessionConfig::kEnvFloatCount, 0.0f);
  std::vector<float> vocal(SessionConfig::kVocalFloatCount, 0.0f);

  // Optional deterministic fixture input if packed.f32 & env.f32 provided in dump_dir
  bool has_fixture = false;
  if (!dump_dir.empty()) {
    std::vector<float> f_packed, f_env;
    if (ReadFloats(dump_dir + "/packed.f32", SessionConfig::kPackedFloatCount, &f_packed) &&
        ReadFloats(dump_dir + "/env.f32", SessionConfig::kEnvFloatCount, &f_env)) {
      packed = std::move(f_packed);
      env = std::move(f_env);
      has_fixture = true;
    }
  }
  if (!has_fixture) {
    for (size_t i = 0; i < packed.size(); ++i) {
      packed[i] = 0.05f * std::sin(static_cast<float>(i) * 0.013f);
    }
    for (size_t i = 0; i < env.size(); ++i) {
      env[i] = 0.1f + 0.05f * std::cos(static_cast<float>(i) * 0.031f);
    }
  }

  // Test two independent slots (pair 0 and pair 1) to verify isolation + ping-pong
  std::vector<float> vocal_p0_b0, vocal_p1_b0;
  std::vector<double> invoke_ms;
  invoke_ms.reserve(static_cast<size_t>(blocks));
  size_t non_finite = 0;

  for (int b = 0; b < blocks; ++b) {
    const auto s0 = std::chrono::steady_clock::now();
    if (!session->RunPair(0, packed.data(), env.data(), vocal.data(), &err)) {
      std::fprintf(stderr, "RUN_FAILED pair=0 block=%d: %s\n", b, err.c_str());
      return 1;
    }
    const auto s1 = std::chrono::steady_clock::now();
    invoke_ms.push_back(
        std::chrono::duration<double, std::milli>(s1 - s0).count());
    for (float v : vocal) {
      if (!std::isfinite(v)) ++non_finite;
    }
    if (b == 0) {
      vocal_p0_b0 = vocal;
      if (!session->RunPair(1, packed.data(), env.data(), vocal.data(), &err)) {
        std::fprintf(stderr, "RUN_FAILED pair=1 block=0: %s\n", err.c_str());
        return 1;
      }
      vocal_p1_b0 = vocal;
    }
  }

  double max_slot_diff = 0.0;
  if (vocal_p0_b0.size() == vocal_p1_b0.size()) {
    for (size_t i = 0; i < vocal_p0_b0.size(); ++i) {
      max_slot_diff = std::max(
          max_slot_diff,
          static_cast<double>(std::fabs(vocal_p0_b0[i] - vocal_p1_b0[i])));
    }
  }

  if (!dump_dir.empty()) {
    WriteFloats(dump_dir + "/vocal_out_b0.f32", vocal_p0_b0);
    WriteFloats(dump_dir + "/vocal_out_last.f32", vocal);
  }

  std::sort(invoke_ms.begin(), invoke_ms.end());
  const double median_ms = invoke_ms[invoke_ms.size() / 2];

  double checksum = 0.0;
  for (size_t i = 0; i < vocal.size(); ++i) {
    checksum += static_cast<double>(vocal[i]) * ((i % 7) + 1);
  }

  std::printf(
      "status=ok threads=%d blocks=%d cache_floats=%zu plan_nodes=%d "
      "fully_xnnpack=%d fp16_native=%d fp16_active=%d "
      "create_ms=%.3f median_invoke_ms=%.3f non_finite=%zu slot_diff=%.9g "
      "last_checksum=%.9f\n",
      session->actual_cpu_threads(), blocks, session->cache_float_count(),
      session->execution_plan_nodes(),
      session->fully_delegated_xnnpack() ? 1 : 0,
      BsTfcTdfCpuSession::IsNativeFp16Supported() ? 1 : 0,
      session->fp16_inference_active() ? 1 : 0, create_ms, median_ms,
      non_finite, max_slot_diff, checksum);

  return (non_finite == 0 && max_slot_diff == 0.0) ? 0 : 1;
}
