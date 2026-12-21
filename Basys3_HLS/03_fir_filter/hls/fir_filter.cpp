/******************************************************************************
 * fir_filter.cpp
 * 11-tap FIR filter example for Basys3 + Vitis HLS 2022.2
 *
 * This version is intentionally simple (one sample per call) so it is easy
 * to control from MicroBlaze via AXI-Lite registers.
 ******************************************************************************/
#include "fir_filter.h"

void fir_filter(data_t sample_in,
                data_t *sample_out,
                ap_uint<1> clear) {
#pragma HLS INTERFACE s_axilite port=return     bundle=CTRL
#pragma HLS INTERFACE s_axilite port=sample_in  bundle=CTRL
#pragma HLS INTERFACE s_axilite port=sample_out bundle=CTRL
#pragma HLS INTERFACE s_axilite port=clear      bundle=CTRL

    static const coef_t taps[N_TAPS] = {
        -2, -5, 12, 35, 60, 78, 60, 35, 12, -5, -2
    };
#pragma HLS ARRAY_PARTITION variable=taps complete dim=1

    static data_t shift_reg[N_TAPS];
#pragma HLS ARRAY_PARTITION variable=shift_reg complete dim=1
#pragma HLS RESET variable=shift_reg

    if (clear) {
        for (int i = 0; i < N_TAPS; i++) {
#pragma HLS UNROLL
            shift_reg[i] = 0;
        }
        *sample_out = 0;
        return;
    }

    // Shift delay line
    for (int i = N_TAPS - 1; i > 0; i--) {
#pragma HLS UNROLL
        shift_reg[i] = shift_reg[i - 1];
    }
    shift_reg[0] = sample_in;

    // MAC
    acc_t acc = 0;
    for (int i = 0; i < N_TAPS; i++) {
#pragma HLS UNROLL
        acc += (acc_t)shift_reg[i] * (acc_t)taps[i];
    }

    // Simple scaling (divide by 256)
    *sample_out = (data_t)(acc >> 8);
}
