/******************************************************************************
 * tb_matvec4x4.cpp
 ******************************************************************************/
#include <iostream>
#include "matvec4x4.h"

int main() {
    data_t a[N * N] = {
        1, 2, 3, 4,
        5, 6, 7, 8,
        2, 0, 1, 3,
        1, 1, 1, 1
    };
    data_t b[N] = {1, 2, 3, 4};
    data_t c[N] = {0, 0, 0, 0};
    data_t expected[N] = {30, 70, 17, 10};

    matvec4x4(a, b, c);

    int errors = 0;
    for (int i = 0; i < N; i++) {
        std::cout << "c[" << i << "]=" << (int)c[i] << " expected=" << (int)expected[i] << std::endl;
        if (c[i] != expected[i]) errors++;
    }

    if (errors == 0) {
        std::cout << "TEST PASS" << std::endl;
        return 0;
    }
    std::cout << "TEST FAIL errors=" << errors << std::endl;
    return 1;
}
