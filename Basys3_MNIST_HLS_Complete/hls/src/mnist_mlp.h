#ifndef MNIST_MLP_H
#define MNIST_MLP_H
#include <stdint.h>

// image: 784 unsigned bytes, row-major 28x28, pixel 0..255.
// result: winning class 0..9. done is driven by ap_ctrl_hs.
void mnist_mlp(volatile uint8_t image[784], uint8_t *result);
#endif
