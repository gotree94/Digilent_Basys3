/* vga_result.h - axi_vga_result IP용 간단 MMIO 드라이버
 * Basys3 AXI VGA (결과 숫자 표시) 레지스터 맵
 *
 * 0x00 CTRL     [0]=enable, [1]=invert
 * 0x04 DIGIT    [3:0]=0~9 표시, 그 외=blank
 * 0x08 FG_COLOR [11:0]=RGB444 (R[11:8],G[7:4],B[3:0])
 * 0x0C BG_COLOR [11:0]=RGB444
 */
#ifndef VGA_RESULT_H
#define VGA_RESULT_H

#include <stdint.h>
#include "xil_io.h"

#define VGA_CTRL_REG    0x00u
#define VGA_DIGIT_REG   0x04u
#define VGA_FG_REG      0x08u
#define VGA_BG_REG      0x0Cu

#define VGA_RGB444(r,g,b) ( (((uint32_t)(r) & 0xF) << 8) | \
                            (((uint32_t)(g) & 0xF) << 4) | \
                             ((uint32_t)(b) & 0xF) )

static inline void vga_result_init(uint32_t base)
{
    Xil_Out32(base + VGA_CTRL_REG,  0x1u);           /* enable */
    Xil_Out32(base + VGA_DIGIT_REG, 0xFu);           /* blank */
    Xil_Out32(base + VGA_FG_REG,    VGA_RGB444(0,15,0)); /* green */
    Xil_Out32(base + VGA_BG_REG,    VGA_RGB444(0,0,0));  /* black */
}

static inline void vga_result_show_digit(uint32_t base, int digit)
{
    Xil_Out32(base + VGA_DIGIT_REG, (uint32_t)digit & 0xFu);
}

static inline void vga_result_set_colors(uint32_t base, uint16_t fg_rgb444, uint16_t bg_rgb444)
{
    Xil_Out32(base + VGA_FG_REG, (uint32_t)fg_rgb444 & 0xFFFu);
    Xil_Out32(base + VGA_BG_REG, (uint32_t)bg_rgb444 & 0xFFFu);
}

static inline void vga_result_enable(uint32_t base, int en)
{
    uint32_t v = Xil_In32(base + VGA_CTRL_REG);
    if (en) v |= 0x1u; else v &= ~0x1u;
    Xil_Out32(base + VGA_CTRL_REG, v);
}

#endif
