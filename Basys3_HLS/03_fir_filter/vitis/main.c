/******************************************************************************
 * Vitis 2022.2 MicroBlaze example for fir_filter HLS IP
 * Sends sample stream to HLS IP and reads filtered output.
 ******************************************************************************/
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "sleep.h"
#include <math.h>

#ifndef XPAR_FIR_FILTER_0_S_AXI_CTRL_BASEADDR
#define XPAR_FIR_FILTER_0_S_AXI_CTRL_BASEADDR 0x44A20000U
#endif

/* Verify offsets in generated xfir_filter_hw.h */
#define REG_SAMPLE_IN   0x10
#define REG_SAMPLE_OUT  0x18
#define REG_CLEAR       0x20

static inline void fir_wr(u32 off, u32 val){ Xil_Out32(XPAR_FIR_FILTER_0_S_AXI_CTRL_BASEADDR + off, val); }
static inline u32  fir_rd(u32 off){ return Xil_In32(XPAR_FIR_FILTER_0_S_AXI_CTRL_BASEADDR + off); }

int main(void) {
    xil_printf("\r\n[FIR] filter demo start\r\n");

    /* clear shift register */
    fir_wr(REG_CLEAR, 1);
    fir_wr(REG_SAMPLE_IN, 0);
    usleep(1000);
    fir_wr(REG_CLEAR, 0);

    for (int i = 0; i < 200; i++) {
        /* simple test signal: low + high frequency component (integer approx) */
        int s = (i % 20 < 10) ? 200 : -200;  // square wave
        if (i % 3 == 0) s += 80;             // small disturbance

        fir_wr(REG_SAMPLE_IN, (u32)(s & 0xFFFF));
        fir_wr(REG_CLEAR, 0);
        usleep(1000);

        int y = (short)(fir_rd(REG_SAMPLE_OUT) & 0xFFFF);
        xil_printf("i=%d in=%d out=%d\r\n", i, s, y);
        usleep(10000);
    }

    while (1) sleep(1);
}
