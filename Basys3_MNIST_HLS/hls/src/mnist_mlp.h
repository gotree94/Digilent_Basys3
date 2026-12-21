#ifndef MNIST_MLP_H
#define MNIST_MLP_H

#include <stdint.h>

#define MNIST_IN_DIM  784
#define MNIST_H1      32
#define MNIST_OUT_DIM 10

// Input image pixels are 0..255 (grayscale)
typedef uint8_t pixel_t;
typedef int8_t  w_t;
typedef int32_t bias_t;
typedef int32_t acc_t;

// Top function for Vitis HLS
// - image : 784-byte input image buffer (BRAM interface; CPU writes via AXI BRAM Controller)
// - pred  : predicted digit (0..9)
// - scores: output logits/scores (INT32) for each class
void mnist_mlp(
    const pixel_t image[MNIST_IN_DIM],
    int32_t *pred,
    int32_t scores[MNIST_OUT_DIM]
);

#endif
