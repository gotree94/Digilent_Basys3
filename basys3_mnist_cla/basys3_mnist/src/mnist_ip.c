/* HLS 최상위 함수. 인터페이스 정의만 담당하고 계산은 mnist_core.c 가 한다. */
#include "mnist_ip.h"

int mnist_ip(const int8_t img[N_IN], int8_t scores[N_OUT])
{
#pragma HLS INTERFACE s_axilite port=img
#pragma HLS INTERFACE s_axilite port=scores
#pragma HLS INTERFACE s_axilite port=return

    int8_t out[N_OUT];
    mnist_infer(img, out);
    COPY: for (int k = 0; k < N_OUT; k++)
        scores[k] = out[k];
    return mnist_argmax(out);
}
