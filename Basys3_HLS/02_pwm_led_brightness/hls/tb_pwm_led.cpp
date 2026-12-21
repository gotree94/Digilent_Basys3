/******************************************************************************
 * tb_pwm_led.cpp - C simulation testbench
 ******************************************************************************/
#include <iostream>
#include "pwm_led.h"

int main() {
    ap_uint<1> led;
    ap_uint<16> cnt;
    int high_count = 0;
    const int cycles = 100;

    // 25% duty: duty=25, period=100
    for (int i = 0; i < cycles; i++) {
        pwm_led(100, 25, 1, &led, &cnt);
        if (led) high_count++;
    }

    std::cout << "High cycles = " << high_count << " / " << cycles << std::endl;
    if (high_count != 25) {
        std::cout << "TEST FAIL" << std::endl;
        return 1;
    }

    // disable check
    pwm_led(100, 25, 0, &led, &cnt);
    if (led != 0) {
        std::cout << "TEST FAIL (disable)" << std::endl;
        return 1;
    }

    std::cout << "TEST PASS" << std::endl;
    return 0;
}
