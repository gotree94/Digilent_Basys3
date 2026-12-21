/******************************************************************************
 * pwm_led.h - Vitis HLS 2022.2 (Basys3)
 * AXI-Lite controllable PWM generator for LED brightness control
 ******************************************************************************/
#ifndef PWM_LED_H
#define PWM_LED_H

#include <ap_int.h>

void pwm_led(ap_uint<16> period,
             ap_uint<16> duty,
             ap_uint<1>  enable,
             ap_uint<1> *led_pwm,
             ap_uint<16> *counter_out);

#endif
