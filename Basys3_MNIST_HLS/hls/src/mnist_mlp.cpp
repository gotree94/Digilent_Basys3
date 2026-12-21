#include "mnist_mlp.h"
#include "weights_int8.h"
#include "weights_scale.h"

// Integer-only inference path (matches python/quantize_export.py)
// Layer 1: z1 = image(uint8 0..255) * W1_q(int8) + B1_q(int32)
//          a1 = relu(z1)
//          a1_q = clamp(round(a1 / A1_SCALE), 0, 127)  (int8), using Q24 reciprocal
// Layer 2: z2 = a1_q * W2_q(int8) + B2_q(int32)
//          pred = argmax(z2)
//
// A1_INV_Q24 = round(2^24 / A1_SCALE) is generated in weights_scale.h
// Q24 is used because A1_SCALE can be much larger than 1.0.

static inline int8_t requant_relu_to_int8(acc_t x) {
#pragma HLS INLINE
    if (x <= 0) return 0;
    // Fixed-point scaling: q = round(x / A1_SCALE) ~= round(x * A1_INV_Q24 / 2^24)
    acc_t scaled = (acc_t)(((int64_t)x * (int64_t)A1_INV_Q24 + (1LL << 23)) >> 24);
    if (scaled > 127) scaled = 127;
    if (scaled < 0) scaled = 0;
    return (int8_t)scaled;
}

void mnist_mlp(
    const pixel_t image[MNIST_IN_DIM],
    int32_t *pred,
    int32_t scores[MNIST_OUT_DIM]
) {
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=pred   bundle=CTRL
#pragma HLS INTERFACE s_axilite port=scores bundle=CTRL
#pragma HLS INTERFACE bram      port=image

#pragma HLS BIND_STORAGE variable=image type=ram_1p impl=bram

    // Local copy of input (optional) and hidden activations
    static int8_t a1_q[MNIST_H1];
#pragma HLS ARRAY_PARTITION variable=a1_q complete dim=1

    // Layer 1: 784 -> 32
L1_NEURON:
    for (int n = 0; n < MNIST_H1; n++) {
#pragma HLS PIPELINE OFF
        acc_t acc = B1_Q[n];
    L1_MAC:
        for (int i = 0; i < MNIST_IN_DIM; i++) {
#pragma HLS PIPELINE II=1
            // W1 layout: [i * MNIST_H1 + n] (same as Python flatten of (784,32))
            acc += (acc_t)image[i] * (acc_t)W1_Q[i * MNIST_H1 + n];
        }
        a1_q[n] = requant_relu_to_int8(acc);
    }

    // Layer 2: 32 -> 10
    int32_t best_score = -2147483648;
    int32_t best_idx = 0;

L2_NEURON:
    for (int m = 0; m < MNIST_OUT_DIM; m++) {
#pragma HLS UNROLL
        acc_t acc2 = B2_Q[m];
    L2_MAC:
        for (int n = 0; n < MNIST_H1; n++) {
#pragma HLS UNROLL
            // W2 layout: [n * MNIST_OUT_DIM + m] (Python flatten of (32,10))
            acc2 += (acc_t)a1_q[n] * (acc_t)W2_Q[n * MNIST_OUT_DIM + m];
        }
        scores[m] = (int32_t)acc2;
        if (acc2 > best_score) {
            best_score = acc2;
            best_idx = m;
        }
    }

    *pred = best_idx;
}



