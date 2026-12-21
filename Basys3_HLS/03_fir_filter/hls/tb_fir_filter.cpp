/******************************************************************************
 * tb_fir_filter.cpp
 ******************************************************************************/
#include <iostream>
#include <fstream>
#include "fir_filter.h"

int main() {
    data_t out;
    int impulse_resp_nonzero = 0;

    // clear
    fir_filter(0, &out, 1);

    // impulse input
    for (int i = 0; i < 32; i++) {
        data_t in = (i == 0) ? (data_t)1000 : (data_t)0;
        fir_filter(in, &out, 0);
        std::cout << i << "," << (int)in << "," << (int)out << std::endl;
        if (out != 0) impulse_resp_nonzero++;
    }

    if (impulse_resp_nonzero == 0) {
        std::cout << "TEST FAIL" << std::endl;
        return 1;
    }
    std::cout << "TEST PASS" << std::endl;
    return 0;
}
