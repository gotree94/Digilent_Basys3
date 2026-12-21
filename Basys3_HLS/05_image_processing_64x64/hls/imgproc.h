/******************************************************************************
 * imgproc.h - Vitis HLS 2022.2 (Basys3)
 * 64x64 grayscale image processing example
 ******************************************************************************/
#ifndef IMGPROC_H
#define IMGPROC_H

#include <ap_int.h>

#define IMG_W 64
#define IMG_H 64
#define IMG_SIZE (IMG_W * IMG_H)

typedef ap_uint<8> u8;

void imgproc(const u8 in_img[IMG_SIZE], u8 out_img[IMG_SIZE], u8 mode, u8 thresh);

#endif
