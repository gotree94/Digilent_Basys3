#include "mnist_mlp.h"
#include "weights_int8.h"
#include "weights_scale.h"

void mnist_mlp(volatile uint8_t image[784], uint8_t *result) {
#pragma HLS INTERFACE ap_memory port=image
#pragma HLS INTERFACE s_axilite port=result bundle=CTRL
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL

    int32_t hidden_acc[32];
    uint8_t hidden[32];
#pragma HLS ARRAY_PARTITION variable=hidden complete
    for (int j = 0; j < 32; ++j) {
#pragma HLS PIPELINE II=1
        int32_t acc = B1[j];
        for (int i = 0; i < 784; ++i) {
#pragma HLS PIPELINE II=1
            acc += (int32_t)image[i] * (int32_t)W1[i][j];
        }
        hidden_acc[j] = acc;
        int64_t scaled = (acc > 0) ? ((int64_t)acc * A1_SCALE_INV_Q24) : 0;
        int32_t code = (int32_t)((scaled + (1LL << 23)) >> 24);
        if (code > 255) code = 255;
        hidden[j] = (uint8_t)code;
    }

    int32_t best_score = -2147483647;
    uint8_t best_class = 0;
    for (int k = 0; k < 10; ++k) {
#pragma HLS PIPELINE II=1
        int32_t acc = B2[k];
        for (int j = 0; j < 32; ++j)
            acc += (int32_t)hidden[j] * (int32_t)W2[j][k];
        if (acc > best_score) { best_score = acc; best_class = (uint8_t)k; }
    }
    *result = best_class;
}
