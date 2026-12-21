/******************************************************************************
 * calc_accel.h
 * Vitis HLS 2022.2 - Basys3 AXI-Lite calculator accelerator
 ******************************************************************************/
#ifndef CALC_ACCEL_H
#define CALC_ACCEL_H

#include <ap_int.h>

void calc_accel(ap_int<32> a,
                ap_int<32> b,
                ap_uint<8> op,
                ap_int<32> *result,
                ap_int<32> *acc_out);

#endif
