#include <cstdio>
#include <cstdint>
#include "mnist_mlp.h"
#include "test_samples.h"

int main() {
    int errors = 0;
    for (int n = 0; n < 5; ++n) {
        uint8_t image[784];
        for (int i = 0; i < 784; ++i) image[i] = TEST_IMAGES[n][i];
        uint8_t result = 255;
        mnist_mlp(image, &result);
        std::printf("sample %d: predicted=%u expected=%u\n",
                    n, (unsigned)result, (unsigned)TEST_LABELS[n]);
        if (result != TEST_LABELS[n]) ++errors;
    }
    if (errors) { std::printf("C SIM FAIL: %d mismatches\n", errors); return 1; }
    std::puts("C SIM PASS");
    return 0;
}
