# 🧩 Digilent Basys3 

<img width="600" height="376" alt="basys-3-2" src="https://github.com/user-attachments/assets/32f80ba8-0add-4b61-a1a8-08d3c30d0bd7" />

### <a href="https://digilent.com/reference/programmable-logic/basys-3/start">Digilent Basys3</a>
   * AMD Artix™ 7 FPGA Trainer Board
   * Features
      * On-chip analog-to-digital converter
   * Key Specifications
      * FPGA Part # XC7A35T-1CPG236C
      * Logic Cells 33,280 in 5200 slices
      * Block RAM 1,800 Kbits
      * DSP Slices 90
      * Internal clock 450 MHz+
   * Connectivity and Onboard I/O
      * Pmod Connectors 3
      * Switches 16
      * Buttons 5
      * User LED 16
      * 7-Seg Display 4-Digit
      * VGA 12-bit
      * USB HID Host (KB/Mouse/Mass Storage)
   * Electrical
      * Power USB 5v (Pins)
      * Logic Level 3.3v


### Basys 3 Abacus Demo


### Basys 3 VGA Pattern Generator

<img width="827" height="627" alt="vga_001" src="https://github.com/user-attachments/assets/2f804cfd-6d39-459f-a721-455779fb1d30" />
<br>
<img width="814" height="389" alt="vga_002" src="https://github.com/user-attachments/assets/ae011cfc-9a2c-4376-bc60-b3dad438e386" />
<br>

<img width="771" height="372" alt="vga_timing_001" src="https://github.com/user-attachments/assets/ce4594bb-a70c-4854-90a2-7f7a72c95836" />
<br>
<img width="758" height="147" alt="vga_timing_002" src="https://github.com/user-attachments/assets/010bc287-b433-4d71-a1fa-a7e4bfedc50f" />
<br>
<img width="717" height="707" alt="vga_timing_003" src="https://github.com/user-attachments/assets/9467e56a-32d6-41a1-b90a-1b8019415282" />
<br>
<img width="674" height="182" alt="vga_timing_004" src="https://github.com/user-attachments/assets/0715d805-37d9-424f-bb67-1f1e227d665d" />
<br>
<img width="603" height="505" alt="vga_timing_005" src="https://github.com/user-attachments/assets/6497a716-d4bf-428d-9f8f-b8bf0e88bf54" />
<br>
<img width="579" height="373" alt="vga_timing_006" src="https://github.com/user-attachments/assets/5b898d84-84fe-4417-9ec0-dadc8e2f023e" />
<br>


## VGA Pattern

```verilog
module vga_colorbar_top(
    input clk,          // 100MHz 클럭
    input reset,        // 리셋 신호
    output [3:0] vgaRed, // VGA 빨간색 (4비트)
    output [3:0] vgaGreen, // VGA 초록색 (4비트)
    output [3:0] vgaBlue, // VGA 파란색 (4비트)
    output Hsync,   // 수평 동기 신호
    output Vsync    // 수직 동기 신호
);

    // 내부 신호들
    wire clk_25MHz;         // 25MHz VGA 클럭
    wire [9:0] h_count;     // 수평 픽셀 카운터
    wire [9:0] v_count;     // 수직 라인 카운터
    wire video_on;          // 비디오 활성 영역 신호
    wire [11:0] rgb_out;    // RGB 출력 (각각 4비트)

    // 클럭 분주기 - 100MHz를 25MHz로 변환
    clk_divider clk_div_inst (
        .clk_in(clk),
        .reset(reset),
        .clk_out(clk_25MHz)
    );

    // VGA 타이밍 생성기
    vga_timing vga_timing_inst (
        .clk(clk_25MHz),
        .reset(reset),
        .h_count(h_count),
        .v_count(v_count),
        .hsync(Hsync),
        .vsync(Vsync),
        .video_on(video_on)
    );

    // 컬러바 패턴 생성기
    colorbar_generator colorbar_gen_inst (
        .h_count(h_count),
        .v_count(v_count),
        .video_on(video_on),
        .rgb_out(rgb_out)
    );

    // RGB 출력 할당
    assign vgaRed = rgb_out[11:8];
    assign vgaGreen = rgb_out[7:4];
    assign vgaBlue = rgb_out[3:0];

endmodule

// 클럭 분주기 모듈
module clk_divider(
    input clk_in,       // 100MHz 입력 클럭
    input reset,
    output reg clk_out  // 25MHz 출력 클럭
);
   
    reg [1:0] counter;
   
    always @(posedge clk_in or posedge reset) begin
        if (reset) begin
            counter <= 0;
            clk_out <= 0;
        end else begin
            counter <= counter + 1;
            if (counter == 1) begin  // 100MHz / 4 = 25MHz
                clk_out <= ~clk_out;
                counter <= 0;
            end
        end
    end
   
endmodule

// VGA 타이밍 생성기
module vga_timing(
    input clk,              // 25MHz 클럭
    input reset,
    output reg [9:0] h_count,   // 수평 픽셀 카운터
    output reg [9:0] v_count,   // 수직 라인 카운터
    output reg hsync,           // 수평 동기 신호
    output reg vsync,           // 수직 동기 신호
    output video_on             // 비디오 활성 영역
);

    // VGA 640x480 @ 60Hz 타이밍 파라미터
    localparam H_DISPLAY = 640;     // 수평 디스플레이 영역
    localparam H_FRONT = 16;        // 수평 프론트 포치
    localparam H_SYNC = 96;         // 수평 동기 펄스
    localparam H_BACK = 48;         // 수평 백 포치
    localparam H_TOTAL = 800;       // 총 수평 픽셀
   
    localparam V_DISPLAY = 480;     // 수직 디스플레이 영역
    localparam V_FRONT = 10;        // 수직 프론트 포치
    localparam V_SYNC = 2;          // 수직 동기 펄스
    localparam V_BACK = 33;         // 수직 백 포치
    localparam V_TOTAL = 525;       // 총 수직 라인
   
    // 수평 및 수직 카운터
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            h_count <= 0;
            v_count <= 0;
        end else begin
            if (h_count == H_TOTAL - 1) begin
                h_count <= 0;
                if (v_count == V_TOTAL - 1)
                    v_count <= 0;
                else
                    v_count <= v_count + 1;
            end else begin
                h_count <= h_count + 1;
            end
        end
    end
   
    // 동기 신호 생성
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            hsync <= 1;
            vsync <= 1;
        end else begin
            // 수평 동기 (negative polarity)
            hsync <= ~((h_count >= H_DISPLAY + H_FRONT) &&
                      (h_count < H_DISPLAY + H_FRONT + H_SYNC));
           
            // 수직 동기 (negative polarity)
            vsync <= ~((v_count >= V_DISPLAY + V_FRONT) &&
                      (v_count < V_DISPLAY + V_FRONT + V_SYNC));
        end
    end
   
    // 비디오 활성 영역 신호
    assign video_on = (h_count < H_DISPLAY) && (v_count < V_DISPLAY);
   
endmodule

// 컬러바 패턴 생성기
module colorbar_generator(
    input [9:0] h_count,    // 수평 픽셀 위치
    input [9:0] v_count,    // 수직 픽셀 위치
    input video_on,         // 비디오 활성 영역
    output reg [11:0] rgb_out   // RGB 출력 (4:4:4)
);

    // 컬러바 너비 (640/8 = 80픽셀)
    localparam BAR_WIDTH = 80;
   
    always @(*) begin
        if (!video_on) begin
            rgb_out = 12'h000;  // 비활성 영역은 검은색
        end else begin
            // 수평 위치에 따라 컬러바 결정
            case (h_count / BAR_WIDTH)
                0: rgb_out = 12'hFFF;  // 흰색
                1: rgb_out = 12'hFF0;  // 노란색
                2: rgb_out = 12'h0FF;  // 시안색
                3: rgb_out = 12'h0F0;  // 초록색
                4: rgb_out = 12'hF0F;  // 마젠타색
                5: rgb_out = 12'hF00;  // 빨간색
                6: rgb_out = 12'h00F;  // 파란색
                7: rgb_out = 12'h000;  // 검은색
                default: rgb_out = 12'h000;
            endcase
        end
    end
   
endmodule
```

## Basys3 XDC

```
## This file is a general .xdc for the Basys3 rev B board
## To use it in a project:
## - uncomment the lines corresponding to used pins
## - rename the used ports (in each line, after get_ports) according to the top level signal names in the project

## Clock signal
set_property -dict { PACKAGE_PIN W5   IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

set_property -dict { PACKAGE_PIN U18   IOSTANDARD LVCMOS33 } [get_ports reset]

## Switches
#set_property -dict { PACKAGE_PIN V17   IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
#set_property -dict { PACKAGE_PIN V16   IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
#set_property -dict { PACKAGE_PIN W16   IOSTANDARD LVCMOS33 } [get_ports {sw[2]}]
#set_property -dict { PACKAGE_PIN W17   IOSTANDARD LVCMOS33 } [get_ports {sw[3]}]
#set_property -dict { PACKAGE_PIN W15   IOSTANDARD LVCMOS33 } [get_ports {sw[4]}]
#set_property -dict { PACKAGE_PIN V15   IOSTANDARD LVCMOS33 } [get_ports {sw[5]}]
#set_property -dict { PACKAGE_PIN W14   IOSTANDARD LVCMOS33 } [get_ports {sw[6]}]
#set_property -dict { PACKAGE_PIN W13   IOSTANDARD LVCMOS33 } [get_ports {sw[7]}]
#set_property -dict { PACKAGE_PIN V2    IOSTANDARD LVCMOS33 } [get_ports {sw[8]}]
#set_property -dict { PACKAGE_PIN T3    IOSTANDARD LVCMOS33 } [get_ports {sw[9]}]
#set_property -dict { PACKAGE_PIN T2    IOSTANDARD LVCMOS33 } [get_ports {sw[10]}]
#set_property -dict { PACKAGE_PIN R3    IOSTANDARD LVCMOS33 } [get_ports {sw[11]}]
#set_property -dict { PACKAGE_PIN W2    IOSTANDARD LVCMOS33 } [get_ports {sw[12]}]
#set_property -dict { PACKAGE_PIN U1    IOSTANDARD LVCMOS33 } [get_ports {sw[13]}]
#set_property -dict { PACKAGE_PIN T1    IOSTANDARD LVCMOS33 } [get_ports {sw[14]}]
#set_property -dict { PACKAGE_PIN R2    IOSTANDARD LVCMOS33 } [get_ports {sw[15]}]


## LEDs
#set_property -dict { PACKAGE_PIN U16   IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
#set_property -dict { PACKAGE_PIN E19   IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
#set_property -dict { PACKAGE_PIN U19   IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
#set_property -dict { PACKAGE_PIN V19   IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
#set_property -dict { PACKAGE_PIN W18   IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
#set_property -dict { PACKAGE_PIN U15   IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
#set_property -dict { PACKAGE_PIN U14   IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
#set_property -dict { PACKAGE_PIN V14   IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
#set_property -dict { PACKAGE_PIN V13   IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
#set_property -dict { PACKAGE_PIN V3    IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
#set_property -dict { PACKAGE_PIN W3    IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
#set_property -dict { PACKAGE_PIN U3    IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
#set_property -dict { PACKAGE_PIN P3    IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
#set_property -dict { PACKAGE_PIN N3    IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
#set_property -dict { PACKAGE_PIN P1    IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
#set_property -dict { PACKAGE_PIN L1    IOSTANDARD LVCMOS33 } [get_ports {led[15]}]


##7 Segment Display
#set_property -dict { PACKAGE_PIN W7   IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]
#set_property -dict { PACKAGE_PIN W6   IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]
#set_property -dict { PACKAGE_PIN U8   IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]
#set_property -dict { PACKAGE_PIN V8   IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]
#set_property -dict { PACKAGE_PIN U5   IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]
#set_property -dict { PACKAGE_PIN V5   IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]
#set_property -dict { PACKAGE_PIN U7   IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]

#set_property -dict { PACKAGE_PIN V7   IOSTANDARD LVCMOS33 } [get_ports dp]

#set_property -dict { PACKAGE_PIN U2   IOSTANDARD LVCMOS33 } [get_ports {an[0]}]
#set_property -dict { PACKAGE_PIN U4   IOSTANDARD LVCMOS33 } [get_ports {an[1]}]
#set_property -dict { PACKAGE_PIN V4   IOSTANDARD LVCMOS33 } [get_ports {an[2]}]
#set_property -dict { PACKAGE_PIN W4   IOSTANDARD LVCMOS33 } [get_ports {an[3]}]


##Buttons
#set_property -dict { PACKAGE_PIN U18   IOSTANDARD LVCMOS33 } [get_ports btnC]
#set_property -dict { PACKAGE_PIN T18   IOSTANDARD LVCMOS33 } [get_ports btnU]
#set_property -dict { PACKAGE_PIN W19   IOSTANDARD LVCMOS33 } [get_ports btnL]
#set_property -dict { PACKAGE_PIN T17   IOSTANDARD LVCMOS33 } [get_ports btnR]
#set_property -dict { PACKAGE_PIN U17   IOSTANDARD LVCMOS33 } [get_ports btnD]


##Pmod Header JA
#set_property -dict { PACKAGE_PIN J1   IOSTANDARD LVCMOS33 } [get_ports {JA[0]}];#Sch name = JA1
#set_property -dict { PACKAGE_PIN L2   IOSTANDARD LVCMOS33 } [get_ports {JA[1]}];#Sch name = JA2
#set_property -dict { PACKAGE_PIN J2   IOSTANDARD LVCMOS33 } [get_ports {JA[2]}];#Sch name = JA3
#set_property -dict { PACKAGE_PIN G2   IOSTANDARD LVCMOS33 } [get_ports {JA[3]}];#Sch name = JA4
#set_property -dict { PACKAGE_PIN H1   IOSTANDARD LVCMOS33 } [get_ports {JA[4]}];#Sch name = JA7
#set_property -dict { PACKAGE_PIN K2   IOSTANDARD LVCMOS33 } [get_ports {JA[5]}];#Sch name = JA8
#set_property -dict { PACKAGE_PIN H2   IOSTANDARD LVCMOS33 } [get_ports {JA[6]}];#Sch name = JA9
#set_property -dict { PACKAGE_PIN G3   IOSTANDARD LVCMOS33 } [get_ports {JA[7]}];#Sch name = JA10

##Pmod Header JB
#set_property -dict { PACKAGE_PIN A14   IOSTANDARD LVCMOS33 } [get_ports {JB[0]}];#Sch name = JB1
#set_property -dict { PACKAGE_PIN A16   IOSTANDARD LVCMOS33 } [get_ports {JB[1]}];#Sch name = JB2
#set_property -dict { PACKAGE_PIN B15   IOSTANDARD LVCMOS33 } [get_ports {JB[2]}];#Sch name = JB3
#set_property -dict { PACKAGE_PIN B16   IOSTANDARD LVCMOS33 } [get_ports {JB[3]}];#Sch name = JB4
#set_property -dict { PACKAGE_PIN A15   IOSTANDARD LVCMOS33 } [get_ports {JB[4]}];#Sch name = JB7
#set_property -dict { PACKAGE_PIN A17   IOSTANDARD LVCMOS33 } [get_ports {JB[5]}];#Sch name = JB8
#set_property -dict { PACKAGE_PIN C15   IOSTANDARD LVCMOS33 } [get_ports {JB[6]}];#Sch name = JB9
#set_property -dict { PACKAGE_PIN C16   IOSTANDARD LVCMOS33 } [get_ports {JB[7]}];#Sch name = JB10

##Pmod Header JC
#set_property -dict { PACKAGE_PIN K17   IOSTANDARD LVCMOS33 } [get_ports {JC[0]}];#Sch name = JC1
#set_property -dict { PACKAGE_PIN M18   IOSTANDARD LVCMOS33 } [get_ports {JC[1]}];#Sch name = JC2
#set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports {JC[2]}];#Sch name = JC3
#set_property -dict { PACKAGE_PIN P18   IOSTANDARD LVCMOS33 } [get_ports {JC[3]}];#Sch name = JC4
#set_property -dict { PACKAGE_PIN L17   IOSTANDARD LVCMOS33 } [get_ports {JC[4]}];#Sch name = JC7
#set_property -dict { PACKAGE_PIN M19   IOSTANDARD LVCMOS33 } [get_ports {JC[5]}];#Sch name = JC8
#set_property -dict { PACKAGE_PIN P17   IOSTANDARD LVCMOS33 } [get_ports {JC[6]}];#Sch name = JC9
#set_property -dict { PACKAGE_PIN R18   IOSTANDARD LVCMOS33 } [get_ports {JC[7]}];#Sch name = JC10

##Pmod Header JXADC
#set_property -dict { PACKAGE_PIN J3   IOSTANDARD LVCMOS33 } [get_ports {JXADC[0]}];#Sch name = XA1_P
#set_property -dict { PACKAGE_PIN L3   IOSTANDARD LVCMOS33 } [get_ports {JXADC[1]}];#Sch name = XA2_P
#set_property -dict { PACKAGE_PIN M2   IOSTANDARD LVCMOS33 } [get_ports {JXADC[2]}];#Sch name = XA3_P
#set_property -dict { PACKAGE_PIN N2   IOSTANDARD LVCMOS33 } [get_ports {JXADC[3]}];#Sch name = XA4_P
#set_property -dict { PACKAGE_PIN K3   IOSTANDARD LVCMOS33 } [get_ports {JXADC[4]}];#Sch name = XA1_N
#set_property -dict { PACKAGE_PIN M3   IOSTANDARD LVCMOS33 } [get_ports {JXADC[5]}];#Sch name = XA2_N
#set_property -dict { PACKAGE_PIN M1   IOSTANDARD LVCMOS33 } [get_ports {JXADC[6]}];#Sch name = XA3_N
#set_property -dict { PACKAGE_PIN N1   IOSTANDARD LVCMOS33 } [get_ports {JXADC[7]}];#Sch name = XA4_N


##VGA Connector
set_property -dict { PACKAGE_PIN G19   IOSTANDARD LVCMOS33 } [get_ports {vgaRed[0]}]
set_property -dict { PACKAGE_PIN H19   IOSTANDARD LVCMOS33 } [get_ports {vgaRed[1]}]
set_property -dict { PACKAGE_PIN J19   IOSTANDARD LVCMOS33 } [get_ports {vgaRed[2]}]
set_property -dict { PACKAGE_PIN N19   IOSTANDARD LVCMOS33 } [get_ports {vgaRed[3]}]
set_property -dict { PACKAGE_PIN N18   IOSTANDARD LVCMOS33 } [get_ports {vgaBlue[0]}]
set_property -dict { PACKAGE_PIN L18   IOSTANDARD LVCMOS33 } [get_ports {vgaBlue[1]}]
set_property -dict { PACKAGE_PIN K18   IOSTANDARD LVCMOS33 } [get_ports {vgaBlue[2]}]
set_property -dict { PACKAGE_PIN J18   IOSTANDARD LVCMOS33 } [get_ports {vgaBlue[3]}]
set_property -dict { PACKAGE_PIN J17   IOSTANDARD LVCMOS33 } [get_ports {vgaGreen[0]}]
set_property -dict { PACKAGE_PIN H17   IOSTANDARD LVCMOS33 } [get_ports {vgaGreen[1]}]
set_property -dict { PACKAGE_PIN G17   IOSTANDARD LVCMOS33 } [get_ports {vgaGreen[2]}]
set_property -dict { PACKAGE_PIN D17   IOSTANDARD LVCMOS33 } [get_ports {vgaGreen[3]}]
set_property -dict { PACKAGE_PIN P19   IOSTANDARD LVCMOS33 } [get_ports Hsync]
set_property -dict { PACKAGE_PIN R19   IOSTANDARD LVCMOS33 } [get_ports Vsync]


##USB-RS232 Interface
#set_property -dict { PACKAGE_PIN B18   IOSTANDARD LVCMOS33 } [get_ports RsRx]
#set_property -dict { PACKAGE_PIN A18   IOSTANDARD LVCMOS33 } [get_ports RsTx]


##USB HID (PS/2)
#set_property -dict { PACKAGE_PIN C17   IOSTANDARD LVCMOS33   PULLUP true } [get_ports PS2Clk]
#set_property -dict { PACKAGE_PIN B17   IOSTANDARD LVCMOS33   PULLUP true } [get_ports PS2Data]


##Quad SPI Flash
##Note that CCLK_0 cannot be placed in 7 series devices. You can access it using the
##STARTUPE2 primitive.
#set_property -dict { PACKAGE_PIN D18   IOSTANDARD LVCMOS33 } [get_ports {QspiDB[0]}]
#set_property -dict { PACKAGE_PIN D19   IOSTANDARD LVCMOS33 } [get_ports {QspiDB[1]}]
#set_property -dict { PACKAGE_PIN G18   IOSTANDARD LVCMOS33 } [get_ports {QspiDB[2]}]
#set_property -dict { PACKAGE_PIN F18   IOSTANDARD LVCMOS33 } [get_ports {QspiDB[3]}]
#set_property -dict { PACKAGE_PIN K19   IOSTANDARD LVCMOS33 } [get_ports QspiCSn]


## Configuration options, can be used for all designs
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]

## SPI configuration mode options for QSPI boot, can be used for all designs
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
```



