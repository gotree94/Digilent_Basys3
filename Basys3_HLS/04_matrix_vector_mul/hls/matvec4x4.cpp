/******************************************************************************
 * matvec4x4.cpp
 * Computes c = A * b, where A is 4x4 and b,c are 4x1.
 *
 * Memory map intention:
 * - a[16], b[4], c[4] exposed through AXI4-Lite bundle for easy MicroBlaze access
 * - a is also bound to BRAM as a demonstration (small matrix storage)
 ******************************************************************************/
#include "matvec4x4.h"

void matvec4x4(data_t a[N * N], data_t b[N], data_t c[N]) {
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=a      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=b      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=c      bundle=CTRL

    // For larger matrices this demonstrates explicit BRAM binding.
#pragma HLS BIND_STORAGE variable=a type=ram_1p impl=bram

    data_t b_local[N];
#pragma HLS ARRAY_PARTITION variable=b_local complete dim=1

    // Copy vector b into local registers for repeated access
    for (int i = 0; i < N; i++) {
#pragma HLS UNROLL
        b_local[i] = b[i];
    }

    // Matrix-vector multiplication
RowLoop:
    for (int i = 0; i < N; i++) {
#pragma HLS PIPELINE OFF
        data_t sum = 0;
    ColLoop:
        for (int j = 0; j < N; j++) {
#pragma HLS UNROLL
            sum += a[i * N + j] * b_local[j];
        }
        c[i] = sum;
    }
}
