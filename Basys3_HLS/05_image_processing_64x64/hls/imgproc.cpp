/******************************************************************************
 * imgproc.cpp
 * 64x64 grayscale image processing for Basys3 + Vitis HLS 2022.2
 *
 * mode:
 *   0 = passthrough
 *   1 = invert
 *   2 = threshold (binary)
 *   3 = Sobel edge (3x3)
 *
 * Notes for Basys3:
 *   - 64x64 = 4096 bytes (fits in BRAM)
 *   - Uses BRAM interfaces for image buffers
 *   - Control/status via AXI4-Lite
 ******************************************************************************/
#include "imgproc.h"

static u8 get_pix(const u8 img[IMG_SIZE], int y, int x) {
#pragma HLS INLINE
    if (x < 0 || x >= IMG_W || y < 0 || y >= IMG_H) return 0;
    return img[y * IMG_W + x];
}

void imgproc(const u8 in_img[IMG_SIZE], u8 out_img[IMG_SIZE], u8 mode, u8 thresh) {
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=mode   bundle=CTRL
#pragma HLS INTERFACE s_axilite port=thresh bundle=CTRL
#pragma HLS INTERFACE bram      port=in_img
#pragma HLS INTERFACE bram      port=out_img

#pragma HLS BIND_STORAGE variable=in_img  type=ram_1p impl=bram
#pragma HLS BIND_STORAGE variable=out_img type=ram_1p impl=bram

RowLoop:
    for (int y = 0; y < IMG_H; y++) {
    ColLoop:
        for (int x = 0; x < IMG_W; x++) {
#pragma HLS PIPELINE II=2
            u8 pix = in_img[y * IMG_W + x];
            u8 out = pix;

            switch (mode) {
            case 0: // passthrough
                out = pix;
                break;

            case 1: // invert
                out = (u8)(255 - pix);
                break;

            case 2: // threshold
                out = (pix >= thresh) ? (u8)255 : (u8)0;
                break;

            case 3: { // Sobel edge
                // 3x3 window
                int p00 = get_pix(in_img, y - 1, x - 1);
                int p01 = get_pix(in_img, y - 1, x);
                int p02 = get_pix(in_img, y - 1, x + 1);
                int p10 = get_pix(in_img, y,     x - 1);
                int p12 = get_pix(in_img, y,     x + 1);
                int p20 = get_pix(in_img, y + 1, x - 1);
                int p21 = get_pix(in_img, y + 1, x);
                int p22 = get_pix(in_img, y + 1, x + 1);

                int gx = -p00 + p02 - 2 * p10 + 2 * p12 - p20 + p22;
                int gy = -p00 - 2 * p01 - p02 + p20 + 2 * p21 + p22;

                int mag = (gx < 0 ? -gx : gx) + (gy < 0 ? -gy : gy); // L1 approx
                if (mag > 255) mag = 255;
                out = (u8)mag;
                break;
            }

            default:
                out = pix;
                break;
            }

            out_img[y * IMG_W + x] = out;
        }
    }
}
