/******************************************************************************
 * calc_accel.cpp
 * Vitis HLS 2022.2 - Basys3 AXI-Lite calculator accelerator
 *
 * op:
 *   0 = add (a+b)
 *   1 = sub (a-b)
 *   2 = mul (a*b)
 *   3 = acc_add (acc += a; result = acc)
 *   4 = acc_clear (acc = 0)
 ******************************************************************************/
#include "calc_accel.h"

void calc_accel(ap_int<32> a,
                ap_int<32> b,
                ap_uint<8> op,
                ap_int<32> *result,
                ap_int<32> *acc_out) {
#pragma HLS INTERFACE s_axilite port=return  bundle=CTRL
#pragma HLS INTERFACE s_axilite port=a       bundle=CTRL
#pragma HLS INTERFACE s_axilite port=b       bundle=CTRL
#pragma HLS INTERFACE s_axilite port=op      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=result  bundle=CTRL
#pragma HLS INTERFACE s_axilite port=acc_out bundle=CTRL

    static ap_int<32> acc = 0;
#pragma HLS RESET variable=acc

    ap_int<32> r = 0;

    switch (op) {
    case 0: // ADD
        r = a + b;
        break;
    case 1: // SUB
        r = a - b;
        break;
    case 2: // MUL
        r = a * b;
        break;
    case 3: // ACC_ADD
        acc = acc + a;
        r = acc;
        break;
    case 4: // ACC_CLEAR
        acc = 0;
        r = acc;
        break;
    default:
        r = 0;
        break;
    }

    *result = r;
    *acc_out = acc;
}
