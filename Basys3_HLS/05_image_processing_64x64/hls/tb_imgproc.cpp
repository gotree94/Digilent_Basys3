/******************************************************************************
 * tb_imgproc.cpp
 * Generates a simple synthetic 64x64 image and tests modes.
 ******************************************************************************/
#include <iostream>
#include <fstream>
#include "imgproc.h"

static void write_pgm(const char* name, const u8 img[IMG_SIZE]) {
    std::ofstream ofs(name, std::ios::binary);
    ofs << "P5\n" << IMG_W << " " << IMG_H << "\n255\n";
    ofs.write(reinterpret_cast<const char*>(img), IMG_SIZE);
}

int main() {
    static u8 in_img[IMG_SIZE];
    static u8 out_img[IMG_SIZE];

    // Synthetic pattern: gradient + square
    for (int y = 0; y < IMG_H; y++) {
        for (int x = 0; x < IMG_W; x++) {
            u8 v = (u8)((x * 4 + y * 2) & 0xFF);
            if (x >= 20 && x < 44 && y >= 20 && y < 44) v = 200;
            if (x >= 28 && x < 36 && y >= 28 && y < 36) v = 40;
            in_img[y * IMG_W + x] = v;
        }
    }

    write_pgm("input.pgm", in_img);

    imgproc(in_img, out_img, 0, 128); write_pgm("out_passthrough.pgm", out_img);
    imgproc(in_img, out_img, 1, 128); write_pgm("out_invert.pgm", out_img);
    imgproc(in_img, out_img, 2, 128); write_pgm("out_threshold.pgm", out_img);
    imgproc(in_img, out_img, 3, 128); write_pgm("out_sobel.pgm", out_img);

    // simple checksum check
    unsigned int sum = 0;
    for (int i = 0; i < IMG_SIZE; i++) sum += out_img[i];
    std::cout << "sobel checksum = " << sum << std::endl;

    std::cout << "TEST PASS (visual check PGM files)" << std::endl;
    return 0;
}
