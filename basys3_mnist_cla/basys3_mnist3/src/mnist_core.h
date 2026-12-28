/* PC, MicroBlaze, HLS 가 함께 쓰는 int8 추론 코어 */
#ifndef MNIST_CORE_H
#define MNIST_CORE_H
#include <stdint.h>

#define N_IN  784
#define N_HID 32
#define N_OUT 10

void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT]);
int  mnist_argmax(const int8_t v[N_OUT]);

#endif
