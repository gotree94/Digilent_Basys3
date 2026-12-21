/******************************************************************************
 * Basys3 MicroBlaze Peripheral Control Demo (Vitis 2022.2)
 *
 * Goal:
 *  - Control Basys3 peripherals from firmware running on MicroBlaze.
 *  - Reuse 7-segment decoder logic from Basys3_advanc (seven_segment_decoder.v)
 *    by wrapping it in a custom AXI4-Lite IP.
 *
 * Peripherals used:
 *  - AXI GPIO (LEDs)            : 16-bit output
 *  - AXI GPIO (Switches/Buttons): CH1=SW(16-bit input), CH2=BTN(5-bit input)
 *  - AXI Uartlite               : USB-UART debug messages
 *  - AXI SevenSeg (custom IP)   : 7-seg digit register interface
 *
 * NOTE:
 *  - After exporting hardware (.xsa) from Vivado 2022.2 and creating the Vitis
 *    platform, check xparameters.h and adjust macros below if needed.
 ******************************************************************************/

#include "xparameters.h"
#include "xgpio.h"
#include "xil_printf.h"
#include "xil_types.h"
#include "xil_io.h"
#include "sleep.h"

/* ---------------------------------------------------------
 * Device ID / Base address compatibility helpers
 * --------------------------------------------------------- */
#if defined(XPAR_AXI_GPIO_LEDS_DEVICE_ID)
#define GPIO_LEDS_DEVICE_ID      XPAR_AXI_GPIO_LEDS_DEVICE_ID
#elif defined(XPAR_GPIO_0_DEVICE_ID)
#define GPIO_LEDS_DEVICE_ID      XPAR_GPIO_0_DEVICE_ID
#else
#error "Cannot find AXI GPIO LED device ID in xparameters.h"
#endif

#if defined(XPAR_AXI_GPIO_INPUT_DEVICE_ID)
#define GPIO_INPUT_DEVICE_ID     XPAR_AXI_GPIO_INPUT_DEVICE_ID
#elif defined(XPAR_GPIO_1_DEVICE_ID)
#define GPIO_INPUT_DEVICE_ID     XPAR_GPIO_1_DEVICE_ID
#else
#error "Cannot find AXI GPIO input device ID in xparameters.h"
#endif

/* Custom 7-seg IP base address (check xparameters.h in your project) */
#if defined(XPAR_AXI_SEVENSEG_0_S00_AXI_BASEADDR)
#define SSEG_BASEADDR            XPAR_AXI_SEVENSEG_0_S00_AXI_BASEADDR
#elif defined(XPAR_AXI_SEVENSEG_0_BASEADDR)
#define SSEG_BASEADDR            XPAR_AXI_SEVENSEG_0_BASEADDR
#else
/* Fallback for manual edit */
#define SSEG_BASEADDR            0x44A00000U
#endif

/* AXI GPIO channels */
#define GPIO_CH1                 1U
#define GPIO_CH2                 2U

/* Basys3 button bit masks (for 5-bit push_buttons GPIO) */
#define BTN_UP                   0x01U
#define BTN_LEFT                 0x02U
#define BTN_RIGHT                0x04U
#define BTN_DOWN                 0x08U
#define BTN_CENTER               0x10U

/* Custom AXI 7-seg register offsets */
#define SSEG_REG_DIGITS          0x00U  /* [15:0]=HEX digits (AN3..AN0 nibbles) */
#define SSEG_REG_CTRL            0x04U  /* [3:0]=dp mask(active-low), [4]=enable */
#define SSEG_REG_STATUS          0x08U  /* [15:0]=refresh counter snapshot */
#define SSEG_REG_RSVD            0x0CU

#define SSEG_CTRL_ENABLE         0x10U
#define SSEG_DP_ALL_OFF          0x0FU

#define SSEG_WR(offset, value)   Xil_Out32((UINTPTR)(SSEG_BASEADDR + (offset)), (u32)(value))
#define SSEG_RD(offset)          Xil_In32((UINTPTR)(SSEG_BASEADDR + (offset)))

/* Demo modes */
typedef enum {
    MODE_SWITCH = 0,
    MODE_COUNTER,
    MODE_MANUAL
} demo_mode_t;

static XGpio GpioLeds;
static XGpio GpioInput;

static void sseg_write(u16 digits_hex, u8 dp_mask, u8 enable)
{
    u32 ctrl = ((u32)(dp_mask & 0x0FU)) | (((u32)(enable & 0x1U)) << 4);
    SSEG_WR(SSEG_REG_DIGITS, (u32)digits_hex);
    SSEG_WR(SSEG_REG_CTRL, ctrl);
}

static void sseg_show_hex16(u16 value)
{
    sseg_write(value, SSEG_DP_ALL_OFF, 1U);
}

static void leds_write(u16 value)
{
    XGpio_DiscreteWrite(&GpioLeds, GPIO_CH1, value);
}

static u16 switches_read(void)
{
    return (u16)(XGpio_DiscreteRead(&GpioInput, GPIO_CH1) & 0xFFFFU);
}

static u8 buttons_read(void)
{
    return (u8)(XGpio_DiscreteRead(&GpioInput, GPIO_CH2) & 0x1FU);
}

static u8 rising_edge(u8 now, u8 prev, u8 mask)
{
    return (u8)(((now & mask) != 0U) && ((prev & mask) == 0U));
}

static const char *mode_name(demo_mode_t mode)
{
    switch (mode) {
    case MODE_SWITCH:  return "SWITCH";
    case MODE_COUNTER: return "COUNTER";
    case MODE_MANUAL:  return "MANUAL";
    default:           return "UNKNOWN";
    }
}

static void print_menu(void)
{
    xil_printf("\r\n============================================\r\n");
    xil_printf(" Basys3 MicroBlaze Peripheral Demo (Vitis 2022.2)\r\n");
    xil_printf("============================================\r\n");
    xil_printf("Mode select by switches:\r\n");
    xil_printf("  SW[15:14]=00 : SWITCH mode (SW -> LED/7SEG)\r\n");
    xil_printf("  SW[15:14]=01 : COUNTER mode (auto increment)\r\n");
    xil_printf("  SW[15:14]=10 : MANUAL mode  (button adjust)\r\n");
    xil_printf("Common controls:\r\n");
    xil_printf("  BTND         : reset counter/manual value\r\n");
    xil_printf("  BTNC         : invert LED output while pressed\r\n");
    xil_printf("Mode details:\r\n");
    xil_printf("  SWITCH  : SW[15:0] shown on LEDs and 7-seg (HEX)\r\n");
    xil_printf("  COUNTER : SW[1:0]=speed, SW[15]=mirror counter to LEDs\r\n");
    xil_printf("  MANUAL  : BTNR=+1, BTNL=-1, BTNU=load SW value\r\n");
    xil_printf("--------------------------------------------\r\n");
}

int main(void)
{
    int status;
    u16 sw = 0;
    u8 btn = 0;
    u8 btn_prev = 0;
    demo_mode_t mode = MODE_SWITCH;
    u16 counter = 0;
    u16 manual_value = 0;
    u32 loop_count = 0;

    xil_printf("\r\n[BOOT] Basys3 MicroBlaze demo starting...\r\n");
    xil_printf("[INFO] SSEG_BASEADDR = 0x%08lx\r\n", (u32)SSEG_BASEADDR);

    /* Init LED GPIO */
    status = XGpio_Initialize(&GpioLeds, GPIO_LEDS_DEVICE_ID);
    if (status != XST_SUCCESS) {
        xil_printf("[ERR] LED GPIO init failed (%d)\r\n", status);
        return XST_FAILURE;
    }
    XGpio_SetDataDirection(&GpioLeds, GPIO_CH1, 0x0000U); /* outputs */

    /* Init input GPIO (SW + BTN) */
    status = XGpio_Initialize(&GpioInput, GPIO_INPUT_DEVICE_ID);
    if (status != XST_SUCCESS) {
        xil_printf("[ERR] INPUT GPIO init failed (%d)\r\n", status);
        return XST_FAILURE;
    }
    XGpio_SetDataDirection(&GpioInput, GPIO_CH1, 0xFFFFU); /* SW inputs */
    XGpio_SetDataDirection(&GpioInput, GPIO_CH2, 0xFFFFU); /* BTN inputs */

    /* Initial state */
    leds_write(0x0000U);
    sseg_write(0x2022U, SSEG_DP_ALL_OFF, 1U); /* "2022" for Vitis 2022.2 demo */
    usleep(300000U);
    sseg_show_hex16(0x0000U);

    print_menu();
    xil_printf("[INFO] Initial SSEG CTRL = 0x%08lx\r\n", SSEG_RD(SSEG_REG_CTRL));
    xil_printf("[INFO] Initial SSEG DIGITS = 0x%08lx\r\n", SSEG_RD(SSEG_REG_DIGITS));
    xil_printf("[MODE] %s\r\n", mode_name(mode));

    while (1) {
        sw = switches_read();
        btn = buttons_read();

        /* Mode selection by SW[15:14] (firmware reads switches and decides behavior)
         * 00: SWITCH mode, 01: COUNTER mode, 10/11: MANUAL mode */
        {
            demo_mode_t new_mode;
            u8 mode_sel = (u8)((sw >> 14) & 0x3U);
            if (mode_sel == 0x0U) new_mode = MODE_SWITCH;
            else if (mode_sel == 0x1U) new_mode = MODE_COUNTER;
            else new_mode = MODE_MANUAL;

            if (new_mode != mode) {
                mode = new_mode;
                xil_printf("[MODE] %s (SW[15:14]=%u)\r\n", mode_name(mode), mode_sel);
            }
        }

        /* Global reset */
        if (rising_edge(btn, btn_prev, BTN_DOWN)) {
            counter = 0;
            manual_value = 0;
            xil_printf("[CMD] Reset values\r\n");
        }

        {
            u8 led_invert = (btn & BTN_CENTER) ? 1U : 0U;

            switch (mode) {
            case MODE_SWITCH: {
                u16 led_val = led_invert ? (u16)(~sw) : sw;
                leds_write(led_val);
                sseg_show_hex16(sw);
                break;
            }

            case MODE_COUNTER: {
                /* SW[1:0] controls speed */
                u32 speed_sel = (u32)(sw & 0x0003U);
                u32 period_ticks = (speed_sel == 0U) ? 20U :
                                   (speed_sel == 1U) ? 10U :
                                   (speed_sel == 2U) ? 5U : 2U;

                if ((loop_count % period_ticks) == 0U) {
                    counter++;
                }

                /* SW[7] selects LED display style in COUNTER mode */
                if ((sw & 0x0080U) != 0U) {
                    u16 led_val = led_invert ? (u16)(~counter) : counter;
                    leds_write(led_val);
                } else {
                    u16 pattern = (u16)(1U << (counter & 0xFU));
                    leds_write(led_invert ? (u16)(~pattern) : pattern);
                }

                /* Blink DP0 every other count */
                {
                    u8 dp_mask = ((counter & 0x1U) == 0U) ? 0x0EU : 0x0FU;
                    sseg_write(counter, dp_mask, 1U);
                }
                break;
            }

            case MODE_MANUAL: {
                /* In MANUAL mode, RIGHT/LEFT adjust value */
                if (rising_edge(btn, btn_prev, BTN_RIGHT)) {
                    manual_value++;
                }
                if (rising_edge(btn, btn_prev, BTN_LEFT)) {
                    if (manual_value > 0U) {
                        manual_value--;
                    }
                }

                /* Also allow quick load from switches by pressing UP (edge) */
                if (rising_edge(btn, btn_prev, BTN_UP)) {
                    manual_value = sw;
                    xil_printf("[CMD] manual_value loaded from SW = 0x%04x\r\n", manual_value);
                }

                {
                    u16 led_val = led_invert ? (u16)(~manual_value) : manual_value;
                    leds_write(led_val);
                    sseg_show_hex16(manual_value);
                }
                break;
            }

            default:
                mode = MODE_SWITCH;
                break;
            }
        }

        /* Periodic status print (about every 2 seconds) */
        if ((loop_count % 40U) == 0U) {
            xil_printf("[STAT] mode=%s sw=0x%04x btn=0x%02x cnt=0x%04x man=0x%04x\r\n",
                       mode_name(mode), sw, btn, counter, manual_value);
        }

        btn_prev = btn;
        loop_count++;
        usleep(50000U); /* 50ms polling period */
    }
}




