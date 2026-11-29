/* Copyright 2021 The TensorFlow Authors. All Rights Reserved.
 * Minimalized for offline bs-tfc-tdf build: no optimized_ops/Eigen/fixedpoint. */
#include "tflite/delegates/xnnpack/quantization_util.h"

#include <algorithm>
#include <cstddef>
#include <cstdint>

#include "fp16.h"  // from @FP16

namespace tflite {
namespace xnnpack {

void DequantizeFloat16(const uint16_t* packed_fp16_data,
                       float* unpacked_fp32_data, size_t tensor_elements) {
  std::transform(packed_fp16_data, packed_fp16_data + tensor_elements,
                 unpacked_fp32_data, fp16_ieee_to_fp32_value);
}

void DequantizeInt8(const int8_t* packed_s8_data, float* unpacked_fp32_data,
                    const RuntimeShape& tensor_shape, int32_t zero_point,
                    double scale) {
  const int flat_size = tensor_shape.FlatSize();
  for (int i = 0; i < flat_size; ++i) {
    unpacked_fp32_data[i] =
        static_cast<float>(scale * (static_cast<int32_t>(packed_s8_data[i]) - zero_point));
  }
}

void PerChannelDequantizeInt8(const int8_t* packed_s8_data,
                              float* unpacked_fp32_data,
                              const RuntimeShape& tensor_shape,
                              const int32_t* zero_points, const float* scales,
                              int32_t quantized_dimension) {
  const int num_dims = tensor_shape.DimensionsCount();
  const int flat_size = tensor_shape.FlatSize();
  if (num_dims <= 0 || quantized_dimension < 0 || quantized_dimension >= num_dims) {
    return;
  }
  int stride = 1;
  for (int d = quantized_dimension + 1; d < num_dims; ++d) {
    stride *= tensor_shape.Dims(d);
  }
  const int q_dim_size = tensor_shape.Dims(quantized_dimension);
  for (int i = 0; i < flat_size; ++i) {
    const int channel = (i / stride) % q_dim_size;
    unpacked_fp32_data[i] =
        scales[channel] * static_cast<float>(static_cast<int32_t>(packed_s8_data[i]) - zero_points[channel]);
  }
}

}  // namespace xnnpack
}  // namespace tflite
