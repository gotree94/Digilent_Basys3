/******************************************************************************
 * Vitis 2022.2 MicroBlaze example for pwm_led HLS IP
 * Sets period/duty/enable registers via AXI-Lite.
 * The PWM output pin is connected to an LED in Vivado block design.
 ******************************************************************************/
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"
#include "sleep.h"

#ifndef XPAR_PWM_LED_0_S_AXI_CTRL_BASEADDR
#define XPAR_PWM_LED_0_S_AXI_CTRL_BASEADDR 0x44A10000U
#endif

/* Verify offsets in generated xpwm_led_hw.h */
#define REG_PERIOD  0x10
#define REG_DUTY    0x18
#define REG_ENABLE  0x20
#define REG_CNT     0x30

static inline void pwm_wr(u32 off, u32 val){ Xil_Out32(XPAR_PWM_LED_0_S_AXI_CTRL_BASEADDR + off, val); }
static inline u32  pwm_rd(u32 off){ return Xil_In32(XPAR_PWM_LED_0_S_AXI_CTRL_BASEADDR + off); }

int main(void) {
    xil_printf("\r\n[PWM] LED brightness demo\r\n");

    pwm_wr(REG_PERIOD, 1000);  // PWM period
    pwm_wr(REG_ENABLE, 1);

    while (1) {
        for (u32 duty = 0; duty <= 1000; duty += 50) {
            pwm_wr(REG_DUTY, duty);
            xil_printf("duty=%lu cnt=%lu\r\n", duty, pwm_rd(REG_CNT));
            usleep(100000);
        }
        for (int duty = 1000; duty >= 0; duty -= 50) {
            pwm_wr(REG_DUTY, (u32)duty);
            usleep(100000);
        }
    }
}

