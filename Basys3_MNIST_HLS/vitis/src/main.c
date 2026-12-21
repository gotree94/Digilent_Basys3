/******************************************************************************
 * Basys3 MNIST HLS demo (Vitis 2022.2 / MicroBlaze)
 *
 * Flow:
 *  1) MicroBlaze writes a 28x28 (784B) image into input BRAM
 *  2) MicroBlaze starts mnist_mlp HLS IP (AXI-Lite)
 *  3) MicroBlaze waits for done and reads prediction + scores
 *  4) Result printed over UART (and can be shown on 7-seg/LED)
 *
 * NOTE:
 *  - Address macros depend on your Vivado block design / xparameters.h
 *  - HLS register offsets depend on generated driver (xmnist_mlp_hw.h)
 *  - This file is a template; adjust names/offsets after platform generation.
 ******************************************************************************/

#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "xtmrctr.h"
#include "sleep.h"
#include <stdint.h>

/* -------------------------------------------------------------------------- */
/* Address configuration (EDIT to match xparameters.h)                        */
/* -------------------------------------------------------------------------- */
#ifndef XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR
#define XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR 0x44A00000U
#endif

/* AXI BRAM Controller base address for mnist_mlp input image buffer (image[784]) */
#ifndef XPAR_AXI_BRAM_CTRL_IMG_BASEADDR
#define XPAR_AXI_BRAM_CTRL_IMG_BASEADDR 0xC0000000U
#endif

/* AXI Timer (optional, for cycle/latency measurement) */
#ifndef XPAR_TMRCTR_0_DEVICE_ID
#define XPAR_TMRCTR_0_DEVICE_ID XPAR_AXI_TIMER_0_DEVICE_ID
#endif

/* -------------------------------------------------------------------------- */
/* HLS block control registers (from xmnist_mlp_hw.h, typical ap_ctrl_hs)      */
/* -------------------------------------------------------------------------- */
#define XMNIST_CTRL_AP_CTRL   0x00
#define XMNIST_CTRL_GIE       0x04
#define XMNIST_CTRL_IER       0x08
#define XMNIST_CTRL_ISR       0x0c

#define XMNIST_CTRL_PRED      0x10  /* ap_return / pred output (verify) */
#define XMNIST_CTRL_SCORES_0  0x20  /* first score element base (verify) */

/* ap_ctrl bits */
#define AP_START 0x1
#define AP_DONE  0x2
#define AP_IDLE  0x4

#define IMG_BYTES 784
#define NUM_CLASSES 10

static XTmrCtr Timer;

static inline void mnist_wr(uint32_t off, uint32_t val) {
    Xil_Out32((UINTPTR)(XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR + off), val);
}
static inline uint32_t mnist_rd(uint32_t off) {
    return Xil_In32((UINTPTR)(XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR + off));
}

static void bram_write_image(const uint8_t *img784) {
    for (int i = 0; i < IMG_BYTES; i++) {
        Xil_Out8((UINTPTR)(XPAR_AXI_BRAM_CTRL_IMG_BASEADDR + i), img784[i]);
    }
}

static void wait_done(void) {
    /* Poll AP_DONE */
    while ((mnist_rd(XMNIST_CTRL_AP_CTRL) & AP_DONE) == 0) {
        /* busy wait */
    }
}

/* Example: embedded sample (replace with UART receive) */
static const uint8_t sample_digit_0_like[IMG_BYTES] = { 0 }; // placeholder

static void run_once(const uint8_t *img) {
    uint32_t t0, t1;
    int32_t pred = -1;
    int32_t scores[NUM_CLASSES];

    bram_write_image(img);

    XTmrCtr_Reset(&Timer, 0);
    XTmrCtr_Start(&Timer, 0);
    t0 = XTmrCtr_GetValue(&Timer, 0);

    /* Start HLS IP */
    mnist_wr(XMNIST_CTRL_AP_CTRL, AP_START);

    /* Wait for completion */
    wait_done();

    t1 = XTmrCtr_GetValue(&Timer, 0);
    XTmrCtr_Stop(&Timer, 0);

    /* Read result registers (adjust offsets to generated header) */
    pred = (int32_t)mnist_rd(XMNIST_CTRL_PRED);
    for (int i = 0; i < NUM_CLASSES; i++) {
        scores[i] = (int32_t)mnist_rd(XMNIST_CTRL_SCORES_0 + i * 4);
    }

    xil_printf("[MNIST] pred=%ld cycles=%lu\r\n", (long)pred, (unsigned long)(t1 - t0));
    xil_printf("scores:");
    for (int i = 0; i < NUM_CLASSES; i++) xil_printf(" %ld", (long)scores[i]);
    xil_printf("\r\n");
}

int main(void) {
    int status;

    xil_printf("\r\n=== Basys3 MNIST HLS Demo ===\r\n");
    xil_printf("Image BRAM base: 0x%08lx\r\n", (unsigned long)XPAR_AXI_BRAM_CTRL_IMG_BASEADDR);
    xil_printf("MNIST IP  base:  0x%08lx\r\n", (unsigned long)XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR);

    status = XTmrCtr_Initialize(&Timer, XPAR_TMRCTR_0_DEVICE_ID);
    if (status != XST_SUCCESS) {
        xil_printf("[WARN] Timer init failed (%d). Continue without cycle count.\r\n", status);
    }

    /* Demo loop: run placeholder sample.
     * Replace with:
     *  - UART image receive (784 bytes)
     *  - button-triggered inference
     *  - 7-seg display of pred
     */
    while (1) {
        run_once(sample_digit_0_like);
        sleep(1);
    }

    return 0;
}
