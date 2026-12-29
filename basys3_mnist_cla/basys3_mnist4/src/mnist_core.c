#include "mnist_core.h"
#include "model_weights.h"

/* int32 ?ˆ„? ê°’ì„ int8 ë²”ìœ„ë¡? ?¬?–‘??™”: round(acc * mult / 2^(31-shift)) */
static int32_t requant(int32_t acc, int32_t mult, int shift)
{
    int total = 31 - shift;
    int64_t round = (int64_t)1 << (total - 1);
    return (int32_t)(((int64_t)acc * mult + round) >> total);
}

static int8_t clamp(int32_t v, int32_t lo)
{
    if (v < lo)  v = lo;
    if (v > 127) v = 127;
    return (int8_t)v;
}

void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT])
{
    int8_t hid[N_HID];

    /* 1ì¸?: 784 -> 32, ReLU */
    L1_NEURON: for (int j = 0; j < N_HID; j++) {
        int32_t acc = B1[j];
        L1_MAC: for (int i = 0; i < N_IN; i++) {
#pragma HLS PIPELINE II=1
            acc += ((int32_t)in[i] - IN1_ZP) * W1[j * N_IN + i];
        }
        /* ReLU: ?‹¤?ˆ˜ 0 ?? int8 ?—?„œ zero point ?´ë¯?ë¡? ?•˜?•œ?´ OUT1_ZP */
        hid[j] = clamp(requant(acc, M1[j], S1[j]) + OUT1_ZP, OUT1_ZP);
    }

    /* 2ì¸?: 32 -> 10, ?™œ?„±?™” ?•¨?ˆ˜ ?—†?Œ */
    L2_NEURON: for (int k = 0; k < N_OUT; k++) {
        int32_t acc = B2[k];
        L2_MAC: for (int j = 0; j < N_HID; j++) {
#pragma HLS PIPELINE II=1
            acc += ((int32_t)hid[j] - IN2_ZP) * W2[k * N_HID + j];
        }
        out[k] = clamp(requant(acc, M2[k], S2[k]) + OUT2_ZP, -128);
    }
}

int mnist_argmax(const int8_t v[N_OUT])
{
    int best = 0;
    ARGMAX: for (int k = 1; k < N_OUT; k++)
        if (v[k] > v[best]) best = k;
    return best;
}
