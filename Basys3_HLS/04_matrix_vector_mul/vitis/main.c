/******************************************************************************
 * Vitis 2022.2 MicroBlaze example for matvec4x4 HLS IP
 * Loads A(4x4), b(4), triggers IP, reads c(4).
 *
 * NOTE: For AXI-Lite arrays, Vitis HLS may expose element addresses.
 * Check generated driver/header and adjust access method.
 ******************************************************************************/
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "sleep.h"

#ifndef XPAR_MATVEC4X4_0_S_AXI_CTRL_BASEADDR
#define XPAR_MATVEC4X4_0_S_AXI_CTRL_BASEADDR 0x44A30000U
#endif

/* Placeholder offsets - replace with generated xmatvec4x4_hw.h values */
#define REG_A_BASE 0x100
#define REG_B_BASE 0x200
#define REG_C_BASE 0x300

static inline void wr(u32 off, u32 val){ Xil_Out32(XPAR_MATVEC4X4_0_S_AXI_CTRL_BASEADDR + off, val); }
static inline u32  rd(u32 off){ return Xil_In32(XPAR_MATVEC4X4_0_S_AXI_CTRL_BASEADDR + off); }

int main(void) {
    int A[16] = {1,2,3,4, 5,6,7,8, 2,0,1,3, 1,1,1,1};
    int b[4]  = {1,2,3,4};

    xil_printf("\r\n[HLS] matvec4x4 demo\r\n");

    for (int i = 0; i < 16; i++) wr(REG_A_BASE + i*4, (u32)A[i]);
    for (int i = 0; i < 4;  i++) wr(REG_B_BASE + i*4, (u32)b[i]);

    /* If ap_ctrl_hs/ap_ctrl_chain is used, start IP here via control register.
       If AXI-Lite function interface is generated as auto-start style, a write may trigger. */

    usleep(10000);

    for (int i = 0; i < 4; i++) {
        int c = (int)rd(REG_C_BASE + i*4);
        xil_printf("c[%d] = %d\r\n", i, c);
    }

    while (1) sleep(1);
}
