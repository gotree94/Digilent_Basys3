/******************************************************************************
 * tb_calc_accel.cpp
 * C simulation testbench for calc_accel
 ******************************************************************************/
#include <iostream>
#include "calc_accel.h"

int main() {
    ap_int<32> a, b, result, acc;
    int errors = 0;

    auto check = [&](ap_int<32> got, ap_int<32> expected, const char* name) {
        if (got != expected) {
            std::cout << "[FAIL] " << name << " got=" << got << " expected=" << expected << std::endl;
            errors++;
        } else {
            std::cout << "[PASS] " << name << " = " << got << std::endl;
        }
    };

    // ADD
    a = 10; b = 20;
    calc_accel(a, b, 0, &result, &acc);
    check(result, 30, "ADD 10+20");

    // SUB
    a = 50; b = 8;
    calc_accel(a, b, 1, &result, &acc);
    check(result, 42, "SUB 50-8");

    // MUL
    a = 7; b = 6;
    calc_accel(a, b, 2, &result, &acc);
    check(result, 42, "MUL 7*6");

    // ACC clear then add
    calc_accel(0, 0, 4, &result, &acc);
    check(result, 0, "ACC_CLEAR");

    calc_accel(5, 0, 3, &result, &acc);
    check(result, 5, "ACC_ADD 5");

    calc_accel(7, 0, 3, &result, &acc);
    check(result, 12, "ACC_ADD 7");

    check(acc, 12, "ACC_OUT");

    if (errors == 0) {
        std::cout << "TEST PASS" << std::endl;
        return 0;
    }
    std::cout << "TEST FAIL errors=" << errors << std::endl;
    return 1;
}
