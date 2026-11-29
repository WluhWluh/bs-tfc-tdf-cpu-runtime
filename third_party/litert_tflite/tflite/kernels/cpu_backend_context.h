/* Copyright 2019 The TensorFlow Authors. All Rights Reserved.
 * Minimalized for offline bs-tfc-tdf build: no ruy/gemmlowp. */
#ifndef TENSORFLOW_LITE_KERNELS_CPU_BACKEND_CONTEXT_H_
#define TENSORFLOW_LITE_KERNELS_CPU_BACKEND_CONTEXT_H_

#include <memory>

#ifdef TFLITE_KERNEL_USE_XNNPACK
#include "pthreadpool.h"  // from @pthreadpool
#endif
#include "tflite/core/c/common.h"
#include "tflite/external_cpu_backend_context.h"

namespace tflite {

class CpuBackendContext final : public TfLiteInternalBackendContext {
 public:
  static CpuBackendContext* GetFromContext(TfLiteContext* context);

  CpuBackendContext();
  ~CpuBackendContext() override;

  void SetMaxNumThreads(int max_num_threads) override;

  int max_num_threads() const { return max_num_threads_; }

  void SetUseCaching(bool flag);

  bool use_caching() const { return use_caching_; }

#ifdef TFLITE_KERNEL_USE_XNNPACK
  pthreadpool_t get_xnnpack_threadpool();
#endif

  void ClearCaches() override {}

 private:
#ifdef TFLITE_KERNEL_USE_XNNPACK
  struct PthreadpoolDeleter {
    void operator()(pthreadpool* p) {
      if (p) {
        pthreadpool_destroy(p);
      }
    }
  };
  std::unique_ptr<pthreadpool, PthreadpoolDeleter> xnnpack_threadpool_;
#endif

  int max_num_threads_;
  bool use_caching_;

  CpuBackendContext(const CpuBackendContext&) = delete;
  CpuBackendContext& operator=(const CpuBackendContext&) = delete;
};

}  // namespace tflite

#endif  // TENSORFLOW_LITE_KERNELS_CPU_BACKEND_CONTEXT_H_
