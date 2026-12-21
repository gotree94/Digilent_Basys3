/******************************************************************************
 * pwm_led.cpp - Vitis HLS 2022.2 (Basys3)
 *
 * Simple PWM IP:
 *  - period/duty/enable are set by software (AXI-Lite)
 *  - led_pwm is an output pin connected to LED
 *  - counter_out is exposed for debug/monitoring
 *
 * Notes:
 *  - ap_ctrl_none is used so the block can run continuously in HW.
 *  - In C simulation, call pwm_led() repeatedly inside a loop to emulate clocks.
 ******************************************************************************/
#include "pwm_led.h"

void pwm_led(ap_uint<16> period,
             ap_uint<16> duty,
             ap_uint<1>  enable,
             ap_uint<1> *led_pwm,
             ap_uint<16> *counter_out) {
#pragma HLS INTERFACE ap_ctrl_none port=return
#pragma HLS INTERFACE s_axilite port=period      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=duty        bundle=CTRL
#pragma HLS INTERFACE s_axilite port=enable      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=counter_out bundle=CTRL
#pragma HLS INTERFACE ap_none   port=led_pwm

    static ap_uint<16> cnt = 0;
#pragma HLS RESET variable=cnt

    ap_uint<1> pwm = 0;

    if (!enable) {
        cnt = 0;
        pwm = 0;
    } else {
        ap_uint<16> safe_period = (period == 0) ? (ap_uint<16>)1 : period;
        ap_uint<16> safe_duty = duty;

        if (safe_duty > safe_period) {
            safe_duty = safe_period; // saturate duty
        }

        pwm = (cnt < safe_duty) ? ap_uint<1>(1) : ap_uint<1>(0);

        if (cnt >= (ap_uint<16>)(safe_period - 1)) {
            cnt = 0;
        } else {
            cnt = cnt + 1;
        }
    }

    *led_pwm = pwm;
    *counter_out = cnt;
}
