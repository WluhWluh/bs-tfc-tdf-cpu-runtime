#include <jni.h>

#include <memory>
#include <string>

#include "bs_tfc_tdf_cpu_session.h"

#ifndef BS_TFC_TDF_JNI_PREFIX
#define BS_TFC_TDF_JNI_PREFIX \
  Java_com_mardous_booming_playback_separation_BsTfcTdfNativeSessionJni
#endif

#define BS_TFC_TDF_JNI_CAT2(prefix, method) prefix##_##method
#define BS_TFC_TDF_JNI_CAT(prefix, method) BS_TFC_TDF_JNI_CAT2(prefix, method)
#define BS_TFC_TDF_JNI_FN(method) BS_TFC_TDF_JNI_CAT(BS_TFC_TDF_JNI_PREFIX, method)

namespace {

using bs_tfc_tdf::BsTfcTdfCpuSession;
using bs_tfc_tdf::SessionConfig;

void ThrowRuntimeException(JNIEnv* env, const char* class_name,
                           const std::string& message) {
  jclass cls = env->FindClass(class_name);
  if (cls != nullptr) {
    env->ThrowNew(cls, message.c_str());
  }
}

BsTfcTdfCpuSession* FromHandle(JNIEnv* env, jlong handle) {
  auto* session = reinterpret_cast<BsTfcTdfCpuSession*>(handle);
  if (session == nullptr) {
    ThrowRuntimeException(env, "java/lang/IllegalStateException",
                          "BsTfcTdfCpuSession handle is closed");
  }
  return session;
}

}  // namespace

extern "C" {

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void* reserved) {
  (void)vm;
  (void)reserved;
  return JNI_VERSION_1_6;
}

JNIEXPORT jlong JNICALL BS_TFC_TDF_JNI_FN(nativeCreate)(
    JNIEnv* env, jclass clazz, jstring model_path, jint num_threads) {
  (void)clazz;
  if (model_path == nullptr) {
    ThrowRuntimeException(env, "java/lang/IllegalArgumentException",
                          "modelPath must not be null");
    return 0;
  }
  const char* path_chars = env->GetStringUTFChars(model_path, nullptr);
  if (path_chars == nullptr) {
    return 0;
  }
  std::string err;
  std::unique_ptr<BsTfcTdfCpuSession> session = BsTfcTdfCpuSession::Create(
      path_chars, static_cast<int>(num_threads), &err);
  env->ReleaseStringUTFChars(model_path, path_chars);

  if (!session) {
    ThrowRuntimeException(
        env, "java/lang/IllegalStateException",
        err.empty() ? "Failed to create bs-tfc-tdf session" : err);
    return 0;
  }
  return reinterpret_cast<jlong>(session.release());
}

JNIEXPORT void JNICALL BS_TFC_TDF_JNI_FN(nativeConfigurePairCount)(
    JNIEnv* env, jclass clazz, jlong handle, jint pair_count) {
  (void)clazz;
  auto* session = FromHandle(env, handle);
  if (!session) return;
  std::string err;
  if (!session->ConfigurePairCount(static_cast<int>(pair_count), &err)) {
    ThrowRuntimeException(env, "java/lang/IllegalArgumentException", err);
  }
}

JNIEXPORT void JNICALL BS_TFC_TDF_JNI_FN(nativeRunPair)(
    JNIEnv* env, jclass clazz, jlong handle, jint pair_index,
    jfloatArray packed_in, jfloatArray env_in, jfloatArray vocal_out) {
  (void)clazz;
  auto* session = FromHandle(env, handle);
  if (!session) return;
  if (!packed_in || !env_in || !vocal_out) {
    ThrowRuntimeException(env, "java/lang/IllegalArgumentException",
                          "Input/output array must not be null");
    return;
  }
  if (env->GetArrayLength(packed_in) !=
          static_cast<jsize>(SessionConfig::kPackedFloatCount) ||
      env->GetArrayLength(env_in) !=
          static_cast<jsize>(SessionConfig::kEnvFloatCount) ||
      env->GetArrayLength(vocal_out) <
          static_cast<jsize>(SessionConfig::kVocalFloatCount)) {
    ThrowRuntimeException(env, "java/lang/IllegalArgumentException",
                          "Array length mismatch");
    return;
  }

  jfloat* packed_ptr = env->GetFloatArrayElements(packed_in, nullptr);
  jfloat* env_ptr = env->GetFloatArrayElements(env_in, nullptr);
  jfloat* vocal_ptr = env->GetFloatArrayElements(vocal_out, nullptr);
  if (!packed_ptr || !env_ptr || !vocal_ptr) {
    if (packed_ptr) env->ReleaseFloatArrayElements(packed_in, packed_ptr, JNI_ABORT);
    if (env_ptr) env->ReleaseFloatArrayElements(env_in, env_ptr, JNI_ABORT);
    if (vocal_ptr) env->ReleaseFloatArrayElements(vocal_out, vocal_ptr, JNI_ABORT);
    return;
  }

  std::string err;
  const bool ok = session->RunPair(static_cast<int>(pair_index), packed_ptr,
                                   env_ptr, vocal_ptr, &err);
  env->ReleaseFloatArrayElements(packed_in, packed_ptr, JNI_ABORT);
  env->ReleaseFloatArrayElements(env_in, env_ptr, JNI_ABORT);
  env->ReleaseFloatArrayElements(vocal_out, vocal_ptr, ok ? 0 : JNI_ABORT);

  if (!ok) {
    ThrowRuntimeException(env, "java/lang/IllegalStateException", err);
  }
}

JNIEXPORT void JNICALL BS_TFC_TDF_JNI_FN(nativeResetPairCache)(
    JNIEnv* env, jclass clazz, jlong handle, jint pair_index) {
  (void)clazz;
  auto* session = FromHandle(env, handle);
  if (!session) return;
  std::string err;
  if (!session->ResetPairCache(static_cast<int>(pair_index), &err)) {
    ThrowRuntimeException(env, "java/lang/IllegalArgumentException", err);
  }
}

JNIEXPORT void JNICALL BS_TFC_TDF_JNI_FN(nativeResetCaches)(
    JNIEnv* env, jclass clazz, jlong handle) {
  (void)clazz;
  auto* session = FromHandle(env, handle);
  if (!session) return;
  session->ResetCaches();
}

JNIEXPORT jint JNICALL BS_TFC_TDF_JNI_FN(nativeGetExecutionPlanNodes)(
    JNIEnv* env, jclass clazz, jlong handle) {
  (void)clazz;
  auto* session = FromHandle(env, handle);
  return session ? static_cast<jint>(session->execution_plan_nodes()) : 0;
}

JNIEXPORT void JNICALL BS_TFC_TDF_JNI_FN(nativeDestroy)(
    JNIEnv* env, jclass clazz, jlong handle) {
  (void)env;
  (void)clazz;
  auto* session = reinterpret_cast<BsTfcTdfCpuSession*>(handle);
  delete session;
}

}  // extern "C"
