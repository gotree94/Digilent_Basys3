/******************************************************************************
 * fir_filter.h - Vitis HLS 2022.2 (Basys3)
 * 11-tap FIR filter (AXI-Lite controlled, scalar input/output per call)
 ******************************************************************************/
#ifndef FIR_FILTER_H
#define FIR_FILTER_H

#include <ap_int.h>

#define N_TAPS 11

typedef ap_int<16>  data_t;
typedef ap_int<32>  acc_t;
typedef ap_int<16>  coef_t;

void fir_filter(data_t sample_in,
                data_t *sample_out,
                ap_uint<1> clear);

#endif
