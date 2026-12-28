# 05. Vivado 2022.2 Block Design

## 1. 프로젝트
1. Create Project → RTL Project, part `xc7a35tcpg236-1` (Basys3 보드 파일 대신 파트 선택을 기준으로 설명)
2. **Tools → Settings → IP → Repository → +** : HLS 의 `impl/ip` 폴더 추가
   * C:\Users\user\AppData\Roaming\Xilinx\Vitis\hls_mnist\solution1\impl\ip
3. **Create Block Design**, 이름 `system`

## 2. MicroBlaze
1. **Add IP(+) → MicroBlaze**
2. 상단 **Run Block Automation**

| 항목 | 값 | 이유 |
|---|---|---|
| Local Memory | 64KB | 코드 + SW 추론용 가중치(약 25KB) |
| Cache | None | 외부 DDR 없음 |
| Debug Module | Debug Only | 다운로드·디버그 |
| Peripheral AXI Port | Enabled | 주변장치 연결 |
| Interrupt Controller | 해제 | 폴링 방식 |
| Clock Connection | New Clocking Wizard (100 MHz) | |

3. (선택) MicroBlaze 더블클릭 → Barrel Shifter, 64-bit Multiplier 사용. SW 추론 속도가 달라집니다.

## 3. 클럭과 리셋
1. Clocking Wizard: 입력 100MHz, 출력 100MHz, Reset Type **Active High**, Board 인터페이스는 Custom
2. `clk_in1` 우클릭 → Make External → 포트 이름 **clk100**
3. 빈 곳 우클릭 → Create Port → 이름 **btnC**, Input, Type **Reset**, Polarity **Active High**
4. btnC 를 clk_wiz 의 `reset` 과 Processor System Reset 의 `ext_reset_in` 에 연결
5. Processor System Reset 더블클릭 → External Reset 이 **Active High** 인지 확인
   (반대면 CPU 가 계속 리셋 상태가 됩니다)
6. clk_wiz `locked` → rst `dcm_locked` 연결 확인

## 4. 주변장치 (Add IP)
| IP | 설정 |
|---|---|
| AXI Uartlite | Baud **115200**, 8 bit, no parity |
| AXI GPIO | All Outputs, Width **16** |
| AXI Timer | 기본값 (사이클 측정) |
| Mnist_ip | 인스턴스 이름 `mnist_ip_0` 유지 |

**Run Connection Automation** 에서 각 IP 의 `S_AXI`(mnist_ip 는 `s_axi_control`)를 MicroBlaze 에 연결합니다.

외부 포트:
- Uartlite 의 `UART` → Make External → 인터페이스 이름 **uart** (핀: uart_rxd, uart_txd)
- GPIO 의 `GPIO` → Make External → 인터페이스 이름 **led** (핀: led_tri_o[15:0])

## 5. 마무리
7세그먼트를 사용하면 **6절을 먼저** 진행한 뒤 이 순서를 따릅니다.

1. **Address Editor** : 모든 주변장치에 주소가 있는지 확인
2. **Validate Design (F6)**
3. Sources 에서 system.bd 우클릭 → **Create HDL Wrapper**
4. **Add Sources → Constraints** : `vivado/basys3.xdc`
5. 래퍼의 포트 이름이 XDC 와 같은지 확인: `clk100, btnC, uart_rxd, uart_txd, led_tri_o`
6. **Generate Bitstream**
7. 확인: Timing Summary 의 **WNS ≥ 0**, Utilization 의 LUT / BRAM / DSP 가 100% 이하
8. **File → Export → Export Hardware → Include bitstream** → `system_wrapper.xsa`

## 6. 7세그먼트 IP (axi_sevenseg) 추가
기존에 만든 `axi_sevenseg.v` 를 프로젝트에 추가해 사용합니다(이 배포본에는 포함하지 않음).

| 오프셋 | 레지스터 | 내용 |
|---|---|---|
| 0x0 | DATA | [15:0] 16진수 4자리 |
| 0x4 | CTRL | [3:0] 자리 켜기, [7:4] 소수점 켜기 |

1. `s_axi` 를 MicroBlaze 에 연결
2. `seg`, `an`, `dp` 를 Make External, 포트 이름도 `seg`, `an`, `dp`
3. 7세그 핀이 XDC 에 없을 때만 `vivado/basys3_sevenseg.xdc` 추가
4. Address Editor 예: `axi_sevenseg_0` = `0x44A0_0000`

GPIO 를 여러 개 쓰는 경우, `main_mb.c` 는 **`axi_gpio_0` 를 16비트 LED** 로 가정합니다.
스위치·버튼용 GPIO 를 쓰면 그 핀도 XDC 에 있어야 하며, BTNC 를 리셋과 버튼 입력에 동시에 지정하면 안 됩니다.


### axi_sevenseg.v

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

### basys3.xdc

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
