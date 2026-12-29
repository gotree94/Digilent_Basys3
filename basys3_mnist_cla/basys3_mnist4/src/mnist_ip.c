/* HLS ìµœìƒ?œ„ ?•¨?ˆ˜. ?¸?„°?˜?´?Š¤ ? •?˜ë§? ?‹´?‹¹?•˜ê³? ê³„ì‚°?? mnist_core.c ê°? ?•œ?‹¤. */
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
