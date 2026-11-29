/* Copyright 2019 The TensorFlow Authors. All Rights Reserved.
 * Minimalized for offline bs-tfc-tdf build: no ruy/gemmlowp. */
#include "tflite/kernels/cpu_backend_context.h"

#include <memory>

#ifdef TFLITE_KERNEL_USE_XNNPACK
#include "pthreadpool.h"  // from @pthreadpool
#endif
#include "tflite/core/c/common.h"
#include "tflite/external_cpu_backend_context.h"
#include "tflite/kernels/op_macros.h"

namespace {
const int kDefaultNumThreadpoolThreads = 1;
}  // namespace

namespace tflite {

CpuBackendContext* CpuBackendContext::GetFromContext(TfLiteContext* context) {
  auto* external_context = static_cast<ExternalCpuBackendContext*>(
      context->GetExternalContext(context, kTfLiteCpuBackendContext));

  if (external_context == nullptr) {
    TF_LITE_FATAL(
        "ExternalCpuBackendContext isn't properly initialized during TFLite "
        "interpreter initialization.");
  }

  auto* cpu_backend_context = static_cast<CpuBackendContext*>(
      external_context->internal_backend_context());
  if (cpu_backend_context == nullptr) {
    cpu_backend_context = new CpuBackendContext();
    cpu_backend_context->SetMaxNumThreads(context->recommended_num_threads);
    external_context->set_internal_backend_context(
        std::unique_ptr<TfLiteInternalBackendContext>(cpu_backend_context));
  }

  return cpu_backend_context;
}

CpuBackendContext::CpuBackendContext() : TfLiteInternalBackendContext() {
  SetMaxNumThreads(kDefaultNumThreadpoolThreads);
  SetUseCaching(false);
}

CpuBackendContext::~CpuBackendContext() {}

void CpuBackendContext::SetMaxNumThreads(int max_num_threads) {
  const int target_num_threads =
      max_num_threads > -1 ? max_num_threads : kDefaultNumThreadpoolThreads;
  max_num_threads_ = target_num_threads;
}

void CpuBackendContext::SetUseCaching(bool flag) { use_caching_ = flag; }

#ifdef TFLITE_KERNEL_USE_XNNPACK
pthreadpool_t CpuBackendContext::get_xnnpack_threadpool() {
  if (!xnnpack_threadpool_ && max_num_threads_ > 1) {
    xnnpack_threadpool_.reset(
        pthreadpool_create(static_cast<size_t>(max_num_threads_)));
  }
  return xnnpack_threadpool_.get();
}
#endif

}  // namespace tflite
