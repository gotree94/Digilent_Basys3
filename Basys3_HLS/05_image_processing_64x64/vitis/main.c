/******************************************************************************
 * Vitis 2022.2 MicroBlaze example for imgproc HLS IP (64x64)
 *
 * This example assumes the HLS BRAM interfaces are connected/mapped so that
 * software can access input/output image buffers. In practice, you may:
 *  - use AXI BRAM Controller(s) for in_img/out_img
 *  - or adapt the HLS interface to AXI-Lite/m_axi for your block design
 *
 * The code below demonstrates the control flow and register programming.
 ******************************************************************************/
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "sleep.h"

#ifndef XPAR_IMGPROC_0_S_AXI_CTRL_BASEADDR
#define XPAR_IMGPROC_0_S_AXI_CTRL_BASEADDR 0x44A40000U
#endif

/* Verify in generated ximgproc_hw.h */
#define REG_MODE    0x10
#define REG_THRESH  0x18

/* Example BRAM base addresses (replace with actual mapped addresses) */
#ifndef IMG_IN_BRAM_BASE
#define IMG_IN_BRAM_BASE  0xC0000000U
#endif
#ifndef IMG_OUT_BRAM_BASE
#define IMG_OUT_BRAM_BASE 0xC0001000U
#endif

#define IMG_W 64
#define IMG_H 64
#define IMG_SIZE (IMG_W*IMG_H)

static inline void img_wr_reg(u32 off, u32 val){ Xil_Out32(XPAR_IMGPROC_0_S_AXI_CTRL_BASEADDR + off, val); }
static inline void bram_wr8(u32 base, u32 idx, u8 val){ Xil_Out8(base + idx, val); }
static inline u8   bram_rd8(u32 base, u32 idx){ return Xil_In8(base + idx); }

int main(void) {
    xil_printf("\r\n[IMGPROC] 64x64 demo start\r\n");

    /* Create a simple test pattern in input BRAM */
    for (int y = 0; y < IMG_H; y++) {
        for (int x = 0; x < IMG_W; x++) {
            u8 v = (u8)((x * 4 + y * 2) & 0xFF);
            if (x >= 20 && x < 44 && y >= 20 && y < 44) v = 200;
            if (x >= 28 && x < 36 && y >= 28 && y < 36) v = 40;
            bram_wr8(IMG_IN_BRAM_BASE, (u32)(y*IMG_W + x), v);
        }
    }

    /* mode 2: threshold */
    img_wr_reg(REG_THRESH, 128);
    img_wr_reg(REG_MODE, 2);

    /* Start/control depends on generated HLS block protocol.
       Add XImgproc_Start() call if ap_ctrl_hs interface is present. */
    usleep(100000);

    /* Print a small 8x8 crop of output */
    for (int y = 0; y < 8; y++) {
        for (int x = 0; x < 8; x++) {
            u8 v = bram_rd8(IMG_OUT_BRAM_BASE, (u32)(y*IMG_W + x));
            xil_printf("%02x ", v);
        }
        xil_printf("\r\n");
    }

    while (1) sleep(1);
}
