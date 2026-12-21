/******************************************************************************
 * matvec4x4.h - Vitis HLS 2022.2 (Basys3)
 * 4x4 matrix-vector multiplication accelerator
 ******************************************************************************/
#ifndef MATVEC4X4_H
#define MATVEC4X4_H

#include <ap_int.h>

#define N 4

typedef ap_int<32> data_t;

void matvec4x4(data_t a[N * N], data_t b[N], data_t c[N]);

#endif
