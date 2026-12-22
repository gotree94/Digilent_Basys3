# Basys3 MicroBlaze 시스템 구축 가이드 (Vivado / Vitis 2022.2)

MicroBlaze + AXI GPIO(LED) + AXI GPIO(SW/BTN) + AXI UARTLite + 커스텀 7세그 컨트롤러

> **검증 범위:** `axi_sevenseg.v`는 Icarus Verilog로 간단한 쓰기·읽기·표시 시뮬레이션을 통과했고, `main.c`는 대체 헤더로 컴파일 확인만 했습니다. Block Design 절차, `build.tcl`, XDC, 실보드 동작은 **Vivado/Vitis 2022.2에서 아직 실행해 보지 않았습니다.**

## 1. 기존 요약에서 바뀐 점

| 항목 | 기존 | 변경 | 이유 |
|---|---|---|---|
| 7세그 IP | `hw/ip_repo/axi_sevenseg_1.0` | RTL **Module Reference** | IP 소스가 없어도 되고, 2022.2 커스텀 IP 드라이버의 Makefile 오류를 피함 |
| 리셋 | 명시 없음 | **BTNC** | 리셋 입력이 분명해야 CPU가 동작함 |
| 버튼 입력 | BTN 5개 | **BTNU/L/R/D 4개** | BTNC를 리셋으로 사용 |
| 클럭 | 명시 없음 | W5의 100 MHz 직접 사용 | Clocking Wizard 불필요 |
| Block Design | 요약만 있음 | 단계별 GUI 절차(5장) | 연결·주소 누락 방지 |

## 2. 시스템 구성

```
                        +----------------------+
  clk(100MHz) --------> |      MicroBlaze      |<---> LMB BRAM 32KB
  BTNC(reset) -> rst_0  |  (Vitis Firmware)    |<---- MDM (JTAG 디버그)
                        +----------+-----------+
                                   | M_AXI_DP
                           AXI Interconnect (1:4)
        ---------------------------------------------------------
        |                |                 |                    |
   gpio_led          gpio_in            uart_0             sevenseg_0
   0x40000000        0x40010000         0x40600000         0x44A00000
   LED[15:0]         CH1 SW[15:0]       9600 8N1           seg/an/dp
                     CH2 BTN[3:0]
```

### 7세그 레지스터

| Offset | 이름 | 내용 |
|---|---|---|
| 0x0 | DATA | [15:0] 16진수 4자리 |
| 0x4 | CTRL | [3:0] 자리 켜기, [7:4] 소수점 켜기 (초기값 0x0F) |

## 3. 폴더 준비

한글과 공백이 없는 짧은 경로를 사용합니다. 아래 파일 3개를 **같은 폴더**에 저장합니다.

```
C:/work/mb_basys3/
 ├─ axi_sevenseg.v
 ├─ basys3.xdc
 └─ main.c
```

## 4. 소스 파일

### 4.1 axi_sevenseg.v

Module Reference의 최상위는 SystemVerilog(`.sv`)가 아닌 `.v`여야 합니다.

```verilog
`timescale 1ns / 1ps
// AXI4-Lite 4-digit 7-segment controller (Basys3, active-low)
//  0x0 DATA : [15:0] 4 hex digits
//  0x4 CTRL : [3:0] digit enable, [7:4] decimal point on
module axi_sevenseg #(
    parameter integer C_S_AXI_DATA_WIDTH = 32,
    parameter integer C_S_AXI_ADDR_WIDTH = 16
)(
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn" *)
    input  wire                            s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 s_axi_aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire                            s_axi_aresetn,

    input  wire [C_S_AXI_ADDR_WIDTH-1:0]   s_axi_awaddr,
    input  wire                            s_axi_awvalid,
    output wire                            s_axi_awready,
    input  wire [C_S_AXI_DATA_WIDTH-1:0]   s_axi_wdata,
    input  wire [C_S_AXI_DATA_WIDTH/8-1:0] s_axi_wstrb,
    input  wire                            s_axi_wvalid,
    output wire                            s_axi_wready,
    output wire [1:0]                      s_axi_bresp,
    output reg                             s_axi_bvalid,
    input  wire                            s_axi_bready,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0]   s_axi_araddr,
    input  wire                            s_axi_arvalid,
    output wire                            s_axi_arready,
    output reg  [C_S_AXI_DATA_WIDTH-1:0]   s_axi_rdata,
    output wire [1:0]                      s_axi_rresp,
    output reg                             s_axi_rvalid,
    input  wire                            s_axi_rready,

    output reg  [6:0]                      seg,   // seg[0]=a ... seg[6]=g
    output reg  [3:0]                      an,
    output reg                             dp
);
    reg [15:0] data_reg;
    reg [7:0]  ctrl_reg;

    // ---------------- write channel ----------------
    wire wr_en = s_axi_awvalid & s_axi_wvalid & ~s_axi_bvalid;
    assign s_axi_awready = wr_en;
    assign s_axi_wready  = wr_en;
    assign s_axi_bresp   = 2'b00;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            data_reg     <= 16'h0000;
            ctrl_reg     <= 8'h0F;
            s_axi_bvalid <= 1'b0;
        end else begin
            if (wr_en) begin
                s_axi_bvalid <= 1'b1;
                case (s_axi_awaddr[3:2])
                    2'd0: begin
                        if (s_axi_wstrb[0]) data_reg[7:0]  <= s_axi_wdata[7:0];
                        if (s_axi_wstrb[1]) data_reg[15:8] <= s_axi_wdata[15:8];
                    end
                    2'd1: if (s_axi_wstrb[0]) ctrl_reg <= s_axi_wdata[7:0];
                    default: ;
                endcase
            end else if (s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // ---------------- read channel ----------------
    assign s_axi_arready = ~s_axi_rvalid;
    assign s_axi_rresp   = 2'b00;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rdata  <= 0;
        end else if (s_axi_arvalid && !s_axi_rvalid) begin
            s_axi_rvalid <= 1'b1;
            case (s_axi_araddr[3:2])
                2'd0:    s_axi_rdata <= {16'd0, data_reg};
                2'd1:    s_axi_rdata <= {24'd0, ctrl_reg};
                default: s_axi_rdata <= 0;
            endcase
        end else if (s_axi_rready) begin
            s_axi_rvalid <= 1'b0;
        end
    end

    // ---------------- display scan ----------------
    reg [17:0] scan_cnt = 0;
    always @(posedge s_axi_aclk) scan_cnt <= scan_cnt + 1'b1;
    wire [1:0] sel = scan_cnt[17:16];

    reg [3:0] nib;
    always @* begin
        case (sel)
            2'd0:    nib = data_reg[3:0];
            2'd1:    nib = data_reg[7:4];
            2'd2:    nib = data_reg[11:8];
            default: nib = data_reg[15:12];
        endcase
    end

    always @(posedge s_axi_aclk) begin
        an <= ~((4'b0001 << sel) & ctrl_reg[3:0]);
        dp <= ~ctrl_reg[4 + sel];
        case (nib)                 // gfedcba, 0 = on
            4'h0: seg <= 7'b1000000;
            4'h1: seg <= 7'b1111001;
            4'h2: seg <= 7'b0100100;
            4'h3: seg <= 7'b0110000;
            4'h4: seg <= 7'b0011001;
            4'h5: seg <= 7'b0010010;
            4'h6: seg <= 7'b0000010;
            4'h7: seg <= 7'b1111000;
            4'h8: seg <= 7'b0000000;
            4'h9: seg <= 7'b0010000;
            4'hA: seg <= 7'b0001000;
            4'hB: seg <= 7'b0000011;
            4'hC: seg <= 7'b1000110;
            4'hD: seg <= 7'b0100001;
            4'hE: seg <= 7'b0000110;
            default: seg <= 7'b0001110;
        endcase
    end
endmodule
```

### 4.2 basys3.xdc

```tcl
## Clock 100MHz
set_property -dict {PACKAGE_PIN W5   IOSTANDARD LVCMOS33} [get_ports {clk}]
create_clock -period 10.000 -name sys_clk -waveform {0.000 5.000} [get_ports clk]

## Reset (BTNC)
set_property -dict {PACKAGE_PIN U18  IOSTANDARD LVCMOS33} [get_ports {reset}]

## Buttons: btn[0]=U, [1]=L, [2]=R, [3]=D
set_property -dict {PACKAGE_PIN T18  IOSTANDARD LVCMOS33} [get_ports {btn[0]}]
set_property -dict {PACKAGE_PIN W19  IOSTANDARD LVCMOS33} [get_ports {btn[1]}]
set_property -dict {PACKAGE_PIN T17  IOSTANDARD LVCMOS33} [get_ports {btn[2]}]
set_property -dict {PACKAGE_PIN U17  IOSTANDARD LVCMOS33} [get_ports {btn[3]}]

## Switches
set_property -dict {PACKAGE_PIN V17  IOSTANDARD LVCMOS33} [get_ports {sw[0]}]
set_property -dict {PACKAGE_PIN V16  IOSTANDARD LVCMOS33} [get_ports {sw[1]}]
set_property -dict {PACKAGE_PIN W16  IOSTANDARD LVCMOS33} [get_ports {sw[2]}]
set_property -dict {PACKAGE_PIN W17  IOSTANDARD LVCMOS33} [get_ports {sw[3]}]
set_property -dict {PACKAGE_PIN W15  IOSTANDARD LVCMOS33} [get_ports {sw[4]}]
set_property -dict {PACKAGE_PIN V15  IOSTANDARD LVCMOS33} [get_ports {sw[5]}]
set_property -dict {PACKAGE_PIN W14  IOSTANDARD LVCMOS33} [get_ports {sw[6]}]
set_property -dict {PACKAGE_PIN W13  IOSTANDARD LVCMOS33} [get_ports {sw[7]}]
set_property -dict {PACKAGE_PIN V2   IOSTANDARD LVCMOS33} [get_ports {sw[8]}]
set_property -dict {PACKAGE_PIN T3   IOSTANDARD LVCMOS33} [get_ports {sw[9]}]
set_property -dict {PACKAGE_PIN T2   IOSTANDARD LVCMOS33} [get_ports {sw[10]}]
set_property -dict {PACKAGE_PIN R3   IOSTANDARD LVCMOS33} [get_ports {sw[11]}]
set_property -dict {PACKAGE_PIN W2   IOSTANDARD LVCMOS33} [get_ports {sw[12]}]
set_property -dict {PACKAGE_PIN U1   IOSTANDARD LVCMOS33} [get_ports {sw[13]}]
set_property -dict {PACKAGE_PIN T1   IOSTANDARD LVCMOS33} [get_ports {sw[14]}]
set_property -dict {PACKAGE_PIN R2   IOSTANDARD LVCMOS33} [get_ports {sw[15]}]

## LEDs
set_property -dict {PACKAGE_PIN U16  IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN E19  IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN U19  IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN V19  IOSTANDARD LVCMOS33} [get_ports {led[3]}]
set_property -dict {PACKAGE_PIN W18  IOSTANDARD LVCMOS33} [get_ports {led[4]}]
set_property -dict {PACKAGE_PIN U15  IOSTANDARD LVCMOS33} [get_ports {led[5]}]
set_property -dict {PACKAGE_PIN U14  IOSTANDARD LVCMOS33} [get_ports {led[6]}]
set_property -dict {PACKAGE_PIN V14  IOSTANDARD LVCMOS33} [get_ports {led[7]}]
set_property -dict {PACKAGE_PIN V13  IOSTANDARD LVCMOS33} [get_ports {led[8]}]
set_property -dict {PACKAGE_PIN V3   IOSTANDARD LVCMOS33} [get_ports {led[9]}]
set_property -dict {PACKAGE_PIN W3   IOSTANDARD LVCMOS33} [get_ports {led[10]}]
set_property -dict {PACKAGE_PIN U3   IOSTANDARD LVCMOS33} [get_ports {led[11]}]
set_property -dict {PACKAGE_PIN P3   IOSTANDARD LVCMOS33} [get_ports {led[12]}]
set_property -dict {PACKAGE_PIN N3   IOSTANDARD LVCMOS33} [get_ports {led[13]}]
set_property -dict {PACKAGE_PIN P1   IOSTANDARD LVCMOS33} [get_ports {led[14]}]
set_property -dict {PACKAGE_PIN L1   IOSTANDARD LVCMOS33} [get_ports {led[15]}]

## 7-Segment
set_property -dict {PACKAGE_PIN W7   IOSTANDARD LVCMOS33} [get_ports {seg[0]}]
set_property -dict {PACKAGE_PIN W6   IOSTANDARD LVCMOS33} [get_ports {seg[1]}]
set_property -dict {PACKAGE_PIN U8   IOSTANDARD LVCMOS33} [get_ports {seg[2]}]
set_property -dict {PACKAGE_PIN V8   IOSTANDARD LVCMOS33} [get_ports {seg[3]}]
set_property -dict {PACKAGE_PIN U5   IOSTANDARD LVCMOS33} [get_ports {seg[4]}]
set_property -dict {PACKAGE_PIN V5   IOSTANDARD LVCMOS33} [get_ports {seg[5]}]
set_property -dict {PACKAGE_PIN U7   IOSTANDARD LVCMOS33} [get_ports {seg[6]}]
set_property -dict {PACKAGE_PIN V7   IOSTANDARD LVCMOS33} [get_ports {dp}]
set_property -dict {PACKAGE_PIN U2   IOSTANDARD LVCMOS33} [get_ports {an[0]}]
set_property -dict {PACKAGE_PIN U4   IOSTANDARD LVCMOS33} [get_ports {an[1]}]
set_property -dict {PACKAGE_PIN V4   IOSTANDARD LVCMOS33} [get_ports {an[2]}]
set_property -dict {PACKAGE_PIN W4   IOSTANDARD LVCMOS33} [get_ports {an[3]}]

## USB-UART
set_property -dict {PACKAGE_PIN B18  IOSTANDARD LVCMOS33} [get_ports {uart_rxd}]
set_property -dict {PACKAGE_PIN A18  IOSTANDARD LVCMOS33} [get_ports {uart_txd}]

## Configuration
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
```

## 5. 하드웨어 구성: Block Design (Vivado 2022.2)

`build.tcl` 없이 GUI에서 진행합니다. 인스턴스 이름과 포트 이름은 **표에 적힌 그대로** 입력해야 XDC, Vitis와 맞습니다.

### 5.1 프로젝트 생성

1. **Create Project**: 이름 `mb_basys3`, 위치 `C:/work/mb_basys3`, **RTL Project**
2. Add Sources에서 `axi_sevenseg.v`, Add Constraints에서 `basys3.xdc`를 추가합니다.
3. Default Part는 **xc7a35tcpg236-1**을 선택하고 Finish
4. 왼쪽 **IP Integrator > Create Block Design**, 이름 `system`

### 5.2 클럭과 리셋 포트

캔버스 빈 곳 우클릭 > **Create Port**

| Port name | Direction | Type | 옵션 |
|---|---|---|---|
| `clk` | Input | Clock | Frequency 100 MHz |
| `reset` | Input | Reset | Polarity **Active High** |

### 5.3 MicroBlaze 추가와 Block Automation

1. `Ctrl+I`(Add IP)로 **MicroBlaze**를 추가합니다.
2. 상단의 **Run Block Automation**을 눌러 다음과 같이 설정합니다.

| 항목 | 값 |
|---|---|
| Local Memory | **32KB** |
| Local Memory ECC | None |
| Cache Configuration | None |
| Debug Module | **Debug Only** |
| Peripheral AXI Port | **Enabled** |
| Interrupt Controller | 체크 해제 |
| Clock Connection | **/clk (100 MHz)** |

3. Local Memory, MDM, Processor System Reset 블록이 생겼는지 확인합니다.
4. `reset` 포트를 Processor System Reset의 `ext_reset_in`에 끌어서 연결합니다. 자동 생성된 다른 리셋 포트가 연결되어 있으면 그 포트를 먼저 삭제합니다.
5. 같은 블록의 `dcm_locked`가 비어 있으면 **Constant** IP(값 1)를 추가해 연결합니다.

### 5.4 주변장치 추가

**Add IP**로 AXI GPIO 2개와 AXI Uartlite 1개를 추가합니다. 7세그는 캔버스 우클릭 > **Add Module** > `axi_sevenseg`를 선택합니다.

블록을 클릭하고 **Block Properties > Name**에서 이름을 바꾼 뒤, 더블클릭해 설정합니다.

| 블록 | 이름 | 설정 |
|---|---|---|
| AXI GPIO | `gpio_led` | **All Outputs** 체크, Width 16 |
| AXI GPIO | `gpio_in` | **All Inputs** 체크, Width 16 / **Enable Dual Channel** 체크 / 채널 2 **All Inputs** 체크, Width 4 |
| AXI Uartlite | `uart_0` | Baud Rate 9600, Data Bits 8, Parity None |
| axi_sevenseg | `sevenseg_0` | 기본값 |

### 5.5 Run Connection Automation (AXI 연결)

상단의 **Run Connection Automation**에서 아래 4개의 AXI 슬레이브**만** 체크합니다. `All Automation`은 선택하지 않습니다.

- `gpio_led/S_AXI`
- `gpio_in/S_AXI`
- `uart_0/S_AXI`
- `sevenseg_0/s_axi`

Clock source 항목은 Auto 또는 `/clk (100 MHz)`로 둡니다. AXI Interconnect(또는 SmartConnect)가 자동으로 생기고 클럭·리셋까지 연결됩니다. GPIO 핀과 UART 핀은 다음 단계에서 직접 연결합니다.

확인: 네 블록의 `s_axi_aclk`, `s_axi_aresetn`이 모두 연결되어 있어야 합니다.

### 5.6 외부 포트 생성과 연결

**Make External**은 이름 뒤에 `_0`이 붙어 XDC와 어긋나므로, **Create Port**를 사용합니다. 벡터 포트는 **Create vector**를 체크합니다. Type은 모두 Other(Data)입니다.

GPIO와 UART 블록의 인터페이스 옆 **+** 를 눌러 펼친 뒤 선을 끌어 연결합니다.

| Port name | Direction | 범위 | 연결할 핀 |
|---|---|---|---|
| `led` | Output | [15:0] | `gpio_led/gpio_io_o` |
| `sw` | Input | [15:0] | `gpio_in/gpio_io_i` |
| `btn` | Input | [3:0] | `gpio_in/gpio2_io_i` |
| `uart_rxd` | Input | 1비트 | `uart_0/rx` |
| `uart_txd` | Output | 1비트 | `uart_0/tx` |
| `seg` | Output | [6:0] | `sevenseg_0/seg` |
| `an` | Output | [3:0] | `sevenseg_0/an` |
| `dp` | Output | 1비트 | `sevenseg_0/dp` |

### 5.7 주소 설정 (Address Editor)

**Address Editor** 탭에서 Base Address와 Range를 아래 값으로 고칩니다. `Unassigned` 항목이 있으면 우클릭 > Assign을 먼저 합니다.

| Slave | Base Address | Range |
|---|---|---|
| Local Memory (Data, Instruction) | 0x0000_0000 | 32K |
| `gpio_led` | 0x4000_0000 | 64K |
| `gpio_in` | 0x4001_0000 | 64K |
| `uart_0` | 0x4060_0000 | 64K |
| `sevenseg_0` | 0x44A0_0000 | 64K |

주소가 겹쳐 입력이 안 되면, 겹치는 항목을 임시 주소(예: 0x4100_0000)로 옮긴 뒤 다시 입력합니다.

### 5.8 검증, Wrapper, 비트스트림

1. **Regenerate Layout** 후 **Validate Design**(F6)을 실행하고 저장합니다.
2. Sources 창에서 `system.bd` 우클릭 > **Create HDL Wrapper** > *Let Vivado manage wrapper*
3. `system_wrapper`가 Top인지 확인합니다. 아니면 우클릭 > **Set as Top**
4. `system_wrapper.v`를 열어 포트 이름이 `clk, reset, led, sw, btn, uart_rxd, uart_txd, seg, an, dp`인지 확인합니다.
5. **Generate Bitstream**
6. **Reports > Timing Summary**의 WNS가 0 이상인지 확인합니다.

### 5.9 하드웨어 내보내기

**File > Export > Export Hardware** > **Include bitstream** > XSA file name `system` > 위치 `C:/work/mb_basys3`

## 6. 펌웨어 (Vitis 2022.2)

### 6.1 Platform 생성

1. Vitis 실행, workspace는 새 폴더(예: `C:/work/mb_basys3/vitis`)를 지정합니다.
2. **File > New > Platform Project**, 이름 `mb_platform`
3. XSA: `system.xsa`, OS: `standalone`, Processor: `microblaze_0`
4. 플랫폼을 선택하고 **Build**(망치 아이콘)
5. BSP Settings의 standalone에서 `stdin`, `stdout`이 `uart_0`인지 확인합니다.

### 6.2 Application 생성

1. **File > New > Application Project**
2. `mb_platform` 선택, 이름 `mb_app`
3. 템플릿은 **Empty Application (C)**
4. `mb_app/src`에 `main.c`를 추가하고 **Build**

### 6.3 main.c

```c
#include <stdint.h>
#include "xil_io.h"
#include "xil_printf.h"
#include "sleep.h"

/* Address Editor의 주소 맵과 반드시 일치해야 함 */
#define LED_BASE   0x40000000U
#define IN_BASE    0x40010000U
#define UART_BASE  0x40600000U
#define SEG_BASE   0x44A00000U

#define GPIO_DATA   0x0
#define GPIO_DATA2  0x8
#define UART_RX     0x0
#define UART_STAT   0x8
#define UART_RX_VALID 0x01
#define SEG_DATA    0x0
#define SEG_CTRL    0x4

#define BTN_U 0x1   /* count up   */
#define BTN_L 0x2   /* mode 전환  */
#define BTN_R 0x4   /* count = 0  */
#define BTN_D 0x8   /* count down */

int main(void)
{
    uint16_t count = 0, shown = 0;
    uint32_t prev_btn = 0;
    int counter_mode = 0, first = 1;

    Xil_Out32(SEG_BASE + SEG_CTRL, 0x0F);
    xil_printf("\r\nBasys3 MicroBlaze ready\r\n");
    xil_printf("keys: m=mode, +=up, -=down, r=reset\r\n");

    while (1) {
        uint32_t sw   = Xil_In32(IN_BASE + GPIO_DATA)  & 0xFFFF;
        uint32_t btn  = Xil_In32(IN_BASE + GPIO_DATA2) & 0xF;
        uint32_t edge = btn & ~prev_btn;      /* 눌리는 순간 */
        prev_btn = btn;

        if (Xil_In32(UART_BASE + UART_STAT) & UART_RX_VALID) {
            char c = (char)Xil_In32(UART_BASE + UART_RX);
            if (c == 'm') edge |= BTN_L;
            if (c == '+') edge |= BTN_U;
            if (c == '-') edge |= BTN_D;
            if (c == 'r') edge |= BTN_R;
        }

        if (edge & BTN_L) {
            counter_mode = !counter_mode;
            first = 1;
        }
        if (edge & BTN_U) count++;
        if (edge & BTN_D) count--;
        if (edge & BTN_R) count = 0;

        uint16_t value = counter_mode ? count : (uint16_t)sw;

        Xil_Out32(LED_BASE + GPIO_DATA, sw);
        Xil_Out32(SEG_BASE + SEG_DATA, value);
        /* 카운터 모드는 맨 왼쪽 자리 점을 켬 */
        Xil_Out32(SEG_BASE + SEG_CTRL, counter_mode ? 0x8F : 0x0F);

        if (first || value != shown) {
            xil_printf("%s = 0x%04x\r\n", counter_mode ? "CNT" : "SW ", value);
            shown = value;
            first = 0;
        }
        usleep(20000);                        /* 디바운스 겸 폴링 주기 */
    }
}
```

### 6.4 실행

1. Basys3의 JP1(모드 점퍼)을 **JTAG**에 두고 USB를 연결한 뒤 전원을 켭니다.
2. 터미널(Vitis Serial Terminal 또는 Tera Term)을 해당 COM 포트, **9600 / 8N1 / flow control 없음**으로 엽니다.
3. **Xilinx > Program Device**로 비트스트림을 내려받습니다.
4. `mb_app` 우클릭 > **Run As > Launch Hardware (Single Application Debug)**

## 7. 동작 확인

| 조작 | 결과 |
|---|---|
| 실행 직후 | 터미널에 `Basys3 MicroBlaze ready` |
| SW 변경 | LED가 따라 켜지고, 7세그에 16진수 표시 |
| BTNL 또는 `m` | SW 모드 ↔ 카운터 모드 (카운터 모드는 왼쪽 점 켜짐) |
| BTNU / `+` | 카운트 증가 (카운터 모드에서 표시) |
| BTND / `-` | 카운트 감소 |
| BTNR / `r` | 카운트 0 |
| BTNC | 시스템 리셋, 프로그램 재시작 |

## 8. 문제 해결

| 증상 | 확인 사항 |
|---|---|
| `axi_sevenseg` 모듈을 못 찾음 | 프로젝트 Sources에 `.v` 파일이 추가되었는지 |
| DRC `NSTD-1`, `UCIO-1` | XDC 추가 여부, 포트 이름 일치 여부 |
| Vitis에서 MicroBlaze 타깃이 없음 | 비트스트림을 먼저 내려받았는지, BTNC를 누르고 있지 않은지, Vivado Hardware Manager를 닫았는지 |
| 터미널에 출력 없음 | COM 포트, 9600 baud, `stdout = uart_0`. 터미널을 연 뒤 BTNC를 눌러 다시 출력 |
| 링크 시 `will not fit in region` | 링커 스크립트가 BRAM을 가리키는지, 큰 `printf` 대신 `xil_printf` 사용 |
| Add Module 목록에 `axi_sevenseg`가 없음 | 파일 확장자가 `.v`인지, Sources에 문법 오류가 없는지 |
| 하드웨어 수정이 반영 안 됨 | Platform 우클릭 > **Update Hardware Specification** 후 다시 Build |

## 부록. Tcl로 한 번에 재생성 (선택)

5장을 익힌 뒤 같은 구성을 빠르게 다시 만들 때 사용합니다. 아래 내용을 `build.tcl`로 저장해 `C:/work/mb_basys3`에 두고, **새 Vivado 세션**의 Tcl Console에서 `source C:/work/mb_basys3/build.tcl`을 실행합니다. `vivado` 하위 폴더에 별도 프로젝트를 만듭니다. 일부 블록 이름(`rst_0`, `axi_ic` 등)은 GUI 자동 생성 이름과 다릅니다.

```tcl
# Vivado 2022.2 : MicroBlaze + GPIO + UARTLite + 7SEG (Basys3)
set here [file dirname [file normalize [info script]]]
cd $here

create_project mb_basys3 $here/vivado -part xc7a35tcpg236-1 -force
add_files -norecurse $here/axi_sevenseg.v
add_files -fileset constrs_1 -norecurse $here/basys3.xdc
update_compile_order -fileset sources_1

create_bd_design system

# ---- external ports ----
create_bd_port -dir I -type clk -freq_hz 100000000 clk
create_bd_port -dir I -type rst reset
set_property CONFIG.POLARITY ACTIVE_HIGH [get_bd_ports reset]
create_bd_port -dir I -from 15 -to 0 sw
create_bd_port -dir I -from 3  -to 0 btn
create_bd_port -dir O -from 15 -to 0 led
create_bd_port -dir I uart_rxd
create_bd_port -dir O uart_txd
create_bd_port -dir O -from 6 -to 0 seg
create_bd_port -dir O -from 3 -to 0 an
create_bd_port -dir O dp

# ---- processor, local memory, debug, reset ----
create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze microblaze_0
set_property -dict [list CONFIG.C_D_AXI {1} CONFIG.C_D_LMB {1} CONFIG.C_I_LMB {1} \
    CONFIG.C_DEBUG_ENABLED {1}] [get_bd_cells microblaze_0]

create_bd_cell -type ip -vlnv xilinx.com:ip:lmb_v10 dlmb
create_bd_cell -type ip -vlnv xilinx.com:ip:lmb_v10 ilmb
create_bd_cell -type ip -vlnv xilinx.com:ip:lmb_bram_if_cntlr dlmb_cntlr
create_bd_cell -type ip -vlnv xilinx.com:ip:lmb_bram_if_cntlr ilmb_cntlr
create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen lmb_bram
set_property -dict [list CONFIG.Memory_Type {True_Dual_Port_RAM} \
    CONFIG.use_bram_block {BRAM_Controller}] [get_bd_cells lmb_bram]
create_bd_cell -type ip -vlnv xilinx.com:ip:mdm mdm_0
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset rst_0
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant const_1

connect_bd_intf_net [get_bd_intf_pins microblaze_0/DLMB] [get_bd_intf_pins dlmb/LMB_M]
connect_bd_intf_net [get_bd_intf_pins microblaze_0/ILMB] [get_bd_intf_pins ilmb/LMB_M]
connect_bd_intf_net [get_bd_intf_pins dlmb/LMB_Sl_0] [get_bd_intf_pins dlmb_cntlr/SLMB]
connect_bd_intf_net [get_bd_intf_pins ilmb/LMB_Sl_0] [get_bd_intf_pins ilmb_cntlr/SLMB]
connect_bd_intf_net [get_bd_intf_pins dlmb_cntlr/BRAM_PORT] [get_bd_intf_pins lmb_bram/BRAM_PORTA]
connect_bd_intf_net [get_bd_intf_pins ilmb_cntlr/BRAM_PORT] [get_bd_intf_pins lmb_bram/BRAM_PORTB]
connect_bd_intf_net [get_bd_intf_pins mdm_0/MBDEBUG_0] [get_bd_intf_pins microblaze_0/DEBUG]

# ---- peripherals ----
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect axi_ic
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {4}] [get_bd_cells axi_ic]

create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio gpio_led
set_property -dict [list CONFIG.C_GPIO_WIDTH {16} CONFIG.C_ALL_OUTPUTS {1}] [get_bd_cells gpio_led]

create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio gpio_in
set_property -dict [list CONFIG.C_GPIO_WIDTH {16} CONFIG.C_ALL_INPUTS {1} \
    CONFIG.C_IS_DUAL {1} CONFIG.C_GPIO2_WIDTH {4} CONFIG.C_ALL_INPUTS_2 {1}] [get_bd_cells gpio_in]

create_bd_cell -type ip -vlnv xilinx.com:ip:axi_uartlite uart_0
set_property -dict [list CONFIG.C_BAUDRATE {9600}] [get_bd_cells uart_0]

create_bd_cell -type module -reference axi_sevenseg sevenseg_0

connect_bd_intf_net [get_bd_intf_pins microblaze_0/M_AXI_DP] [get_bd_intf_pins axi_ic/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M00_AXI] [get_bd_intf_pins gpio_led/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M01_AXI] [get_bd_intf_pins gpio_in/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M02_AXI] [get_bd_intf_pins uart_0/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M03_AXI] [get_bd_intf_pins sevenseg_0/s_axi]

# ---- clock ----
connect_bd_net [get_bd_ports clk] [get_bd_pins {
    microblaze_0/Clk dlmb/LMB_Clk ilmb/LMB_Clk dlmb_cntlr/LMB_Clk ilmb_cntlr/LMB_Clk
    rst_0/slowest_sync_clk
    axi_ic/ACLK axi_ic/S00_ACLK axi_ic/M00_ACLK axi_ic/M01_ACLK axi_ic/M02_ACLK axi_ic/M03_ACLK
    gpio_led/s_axi_aclk gpio_in/s_axi_aclk uart_0/s_axi_aclk sevenseg_0/s_axi_aclk }]

# ---- reset ----
connect_bd_net [get_bd_ports reset] [get_bd_pins rst_0/ext_reset_in]
connect_bd_net [get_bd_pins const_1/dout] [get_bd_pins rst_0/dcm_locked]
connect_bd_net [get_bd_pins mdm_0/Debug_SYS_Rst] [get_bd_pins rst_0/mb_debug_sys_rst]
connect_bd_net [get_bd_pins rst_0/mb_reset] [get_bd_pins microblaze_0/Reset]
connect_bd_net [get_bd_pins rst_0/bus_struct_reset] [get_bd_pins {
    dlmb/SYS_Rst ilmb/SYS_Rst dlmb_cntlr/LMB_Rst ilmb_cntlr/LMB_Rst }]
connect_bd_net [get_bd_pins rst_0/interconnect_aresetn] [get_bd_pins axi_ic/ARESETN]
connect_bd_net [get_bd_pins rst_0/peripheral_aresetn] [get_bd_pins {
    axi_ic/S00_ARESETN axi_ic/M00_ARESETN axi_ic/M01_ARESETN axi_ic/M02_ARESETN axi_ic/M03_ARESETN
    gpio_led/s_axi_aresetn gpio_in/s_axi_aresetn uart_0/s_axi_aresetn sevenseg_0/s_axi_aresetn }]

# ---- I/O ----
connect_bd_net [get_bd_pins gpio_led/gpio_io_o] [get_bd_ports led]
connect_bd_net [get_bd_ports sw]  [get_bd_pins gpio_in/gpio_io_i]
connect_bd_net [get_bd_ports btn] [get_bd_pins gpio_in/gpio2_io_i]
connect_bd_net [get_bd_ports uart_rxd] [get_bd_pins uart_0/rx]
connect_bd_net [get_bd_pins uart_0/tx] [get_bd_ports uart_txd]
connect_bd_net [get_bd_pins sevenseg_0/seg] [get_bd_ports seg]
connect_bd_net [get_bd_pins sevenseg_0/an]  [get_bd_ports an]
connect_bd_net [get_bd_pins sevenseg_0/dp]  [get_bd_ports dp]

# ---- address map ----
proc map {space seg offset range} {
    assign_bd_address -offset $offset -range $range -force \
        -target_address_space [get_bd_addr_spaces microblaze_0/$space] [get_bd_addr_segs $seg]
}
map Data        dlmb_cntlr/SLMB/Mem  0x00000000 32K
map Instruction ilmb_cntlr/SLMB/Mem  0x00000000 32K
map Data        gpio_led/S_AXI/Reg   0x40000000 64K
map Data        gpio_in/S_AXI/Reg    0x40010000 64K
map Data        uart_0/S_AXI/Reg     0x40600000 64K
map Data        sevenseg_0/s_axi/reg0 0x44A00000 64K

regenerate_bd_layout
validate_bd_design
save_bd_design

# ---- wrapper, bitstream, XSA ----
set wrapper [make_wrapper -files [get_files system.bd] -top]
add_files -norecurse $wrapper
set_property top system_wrapper [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "Build failed. Check the synth_1 / impl_1 logs."
}
write_hw_platform -fixed -include_bit -force -file $here/system.xsa
puts "DONE: $here/system.xsa"
```
