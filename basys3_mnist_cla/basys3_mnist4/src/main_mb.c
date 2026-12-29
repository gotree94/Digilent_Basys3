/* MicroBlaze 응용: UART 로 784 픽셀 수신 -> 추론 -> 결과 송신/LED 표시
 * USE_HW_IP 0 : SW 추론만 (HLS IP 없이 먼저 동작 확인)
 * USE_HW_IP 1 : SW 와 HW IP 를 모두 실행해 결과와 사이클 수 비교
 */
#define USE_HW_IP 0

#include "xparameters.h"
#include "xil_printf.h"
#include "xuartlite_l.h"
#include "xgpio.h"
#include "xtmrctr.h"
#include "xil_io.h"
#include "mnist_core.h"
#if USE_HW_IP
#include "xmnist_ip.h"
#endif

/* AXI VGA 결과 표시 IP (vivado/rtl/axi_vga_result.v)
 * Address Editor에 axi_vga_result_0 추가 시 XPAR_AXI_VGA_RESULT_0_BASEADDR 자동 정의
 */
#ifdef XPAR_AXI_VGA_RESULT_0_BASEADDR
#include "vga_result.h"
#define VGA_EN 1
#else
#define VGA_EN 0
#endif

/* 7세그 IP(axi_sevenseg) 레지스터
 *  0x0 DATA : [15:0] 16진수 4자리
 *  0x4 CTRL : [3:0] 자리 켜기, [7:4] 소수점 켜기
 */
#ifdef XPAR_AXI_SEVENSEG_0_BASEADDR
#define SEG_BASE XPAR_AXI_SEVENSEG_0_BASEADDR
#else
#define SEG_BASE 0x44A00000u      /* Address Editor 의 axi_sevenseg_0 주소 */
#endif
#define SEG_DATA 0x0
#define SEG_CTRL 0x4

static XGpio   led;
static XTmrCtr tmr;
static int8_t  img[N_IN];
#if USE_HW_IP
static XMnist_ip ip;
#endif

/* 오른쪽 끝 자리에 숫자 하나만 표시 (VGA 있으면 함께 표시) */
static void show_digit(int d)
{
    Xil_Out32(SEG_BASE + SEG_DATA, (uint32_t)d & 0xF);
    Xil_Out32(SEG_BASE + SEG_CTRL, 0x01);
#if VGA_EN
    vga_result_show_digit(XPAR_AXI_VGA_RESULT_0_BASEADDR, d);
#endif
}

static uint8_t rx(void)
{
    return XUartLite_RecvByte(XPAR_UARTLITE_0_BASEADDR);
}

/* 헤더 AA 55 를 기다린 뒤 픽셀 784 개 수신. q = pixel - 128 */
static void recv_image(void)
{
    uint8_t prev = 0, cur = 0;
    while (!(prev == 0xAA && cur == 0x55)) {
        prev = cur;
        cur = rx();
    }
    for (int i = 0; i < N_IN; i++)
        img[i] = (int8_t)((int)rx() - 128);
}

static void timer_start(void)
{
    XTmrCtr_Reset(&tmr, 0);
    XTmrCtr_Start(&tmr, 0);
}

static uint32_t timer_stop(void)
{
    XTmrCtr_Stop(&tmr, 0);
    return XTmrCtr_GetValue(&tmr, 0);
}

int main(void)
{
    int8_t scores[N_OUT];

    XGpio_Initialize(&led, XPAR_GPIO_0_DEVICE_ID);
    XGpio_SetDataDirection(&led, 1, 0x0000);          /* 전부 출력 */
    XTmrCtr_Initialize(&tmr, XPAR_TMRCTR_0_DEVICE_ID);
#if USE_HW_IP
    if (XMnist_ip_Initialize(&ip, XPAR_MNIST_IP_0_DEVICE_ID) != XST_SUCCESS) {
        xil_printf("mnist_ip init fail\r\n");
        return -1;
    }
#endif
    Xil_Out32(SEG_BASE + SEG_CTRL, 0x00);              /* 결과 전에는 끔 */
#if VGA_EN
    vga_result_init(XPAR_AXI_VGA_RESULT_0_BASEADDR);   /* VGA 표시 초기화 */
#endif
    xil_printf("MNIST ready\r\n");

    while (1) {
        recv_image();

        timer_start();
        mnist_infer(img, scores);
        int sw = mnist_argmax(scores);
        uint32_t sw_cyc = timer_stop();

#if USE_HW_IP
        int8_t hw_scores[N_OUT];
        timer_start();                /* 데이터 전송 시간까지 포함해 측정 */
        XMnist_ip_Write_img_Bytes(&ip, 0, (char *)img, N_IN);
        XMnist_ip_Start(&ip);
        while (!XMnist_ip_IsDone(&ip))
            ;
        int hw = (int)XMnist_ip_Get_return(&ip);
        uint32_t hw_cyc = timer_stop();
        XMnist_ip_Read_scores_Bytes(&ip, 0, (char *)hw_scores, N_OUT);

        int same = 1;
        for (int k = 0; k < N_OUT; k++)
            if (hw_scores[k] != scores[k]) same = 0;
        XGpio_DiscreteWrite(&led, 1, 1u << hw);       /* 인식한 숫자 위치의 LED */
        show_digit(hw);
        xil_printf("sw=%d hw=%d match=%d sw_cyc=%d hw_cyc=%d\r\n",
                   sw, hw, same, (int)sw_cyc, (int)hw_cyc);
#else
        XGpio_DiscreteWrite(&led, 1, 1u << sw);
        show_digit(sw);
        xil_printf("sw=%d sw_cyc=%d\r\n", sw, (int)sw_cyc);
#endif
    }
}
