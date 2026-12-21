#include <iostream>
#include <fstream>
#include <cstdint>
#include "mnist_mlp.h"
#include "test_samples.h"

int main() {
    int errors = 0;
    for (int t = 0; t < N_TEST_SAMPLES; t++) {
        const uint8_t* img = &TEST_IMAGES[t * MNIST_IN_DIM];
        int32_t pred = -1;
        int32_t scores[MNIST_OUT_DIM] = {0};

        mnist_mlp(img, &pred, scores);

        std::cout << "sample " << t << " label=" << TEST_LABELS[t] << " pred=" << pred << " scores=";
        for (int i = 0; i < MNIST_OUT_DIM; i++) std::cout << scores[i] << " ";
        std::cout << std::endl;

        if (pred != TEST_LABELS[t]) {
            std::cout << "  [MISMATCH]" << std::endl;
            errors++;
        } else {
            std::cout << "  [OK]" << std::endl;
        }
    }

    // Pixel-sum sanity check (helps catch byte-order/layout issues)
    uint32_t sum = 0;
    for (int i = 0; i < MNIST_IN_DIM; i++) sum += TEST_IMAGES[i];
    std::cout << "sample0 pixel sum = " << sum << std::endl;

    if (errors == 0) {
        std::cout << "TEST PASS" << std::endl;
        return 0;
    }
    std::cout << "TEST FAIL errors=" << errors << " / " << N_TEST_SAMPLES << std::endl;
    // For template projects a mismatch can happen after retraining; return nonzero for visibility.
    return 1;
}
