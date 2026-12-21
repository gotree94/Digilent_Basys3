/******************************************************************************
 * Vitis 2022.2 MicroBlaze example for calc_accel HLS IP
 * - Reads switches/buttons (concept)
 * - Writes a,b,op registers to HLS IP
 * - Reads result/acc and prints over UART (xil_printf)
 *
 * NOTE: Register offsets/names depend on generated xcalc_accel_hw.h.
 *       Use the generated driver header from Vitis after platform creation.
 ******************************************************************************/
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "sleep.h"

/* Replace with generated base address macro from xparameters.h */
#ifndef XPAR_CALC_ACCEL_0_S_AXI_CTRL_BASEADDR
#define XPAR_CALC_ACCEL_0_S_AXI_CTRL_BASEADDR 0x44A00000U
#endif

/* Example offsets (VERIFY in generated xcalc_accel_hw.h) */
#define REG_A       0x10
#define REG_B       0x18
#define REG_OP      0x20
#define REG_RESULT  0x28
#define REG_ACC     0x30

static inline void calc_write(u32 off, u32 val) {
    Xil_Out32(XPAR_CALC_ACCEL_0_S_AXI_CTRL_BASEADDR + off, val);
}
static inline u32 calc_read(u32 off) {
    return Xil_In32(XPAR_CALC_ACCEL_0_S_AXI_CTRL_BASEADDR + off);
}

int main(void) {
    xil_printf("\r\n[HLS] calc_accel demo start\r\n");

    /* Example: 10 + 20 */
    calc_write(REG_A, 10);
    calc_write(REG_B, 20);
    calc_write(REG_OP, 0); /* add */
    usleep(1000);
    xil_printf("ADD result=%ld acc=%ld\r\n", (long)calc_read(REG_RESULT), (long)calc_read(REG_ACC));

    /* Example: 7 * 6 */
    calc_write(REG_A, 7);
    calc_write(REG_B, 6);
    calc_write(REG_OP, 2); /* mul */
    usleep(1000);
    xil_printf("MUL result=%ld acc=%ld\r\n", (long)calc_read(REG_RESULT), (long)calc_read(REG_ACC));

    /* ACC add */
    calc_write(REG_A, 5);
    calc_write(REG_OP, 3); /* acc_add */
    usleep(1000);
    xil_printf("ACC_ADD result=%ld acc=%ld\r\n", (long)calc_read(REG_RESULT), (long)calc_read(REG_ACC));

    while (1) {
        /* In real project: read SW/BTN and issue operations */
        usleep(500000);
    }
}
