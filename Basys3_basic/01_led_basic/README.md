# 01. LED 기본 출력

## 학습 목표
- Verilog 모듈의 기본 구조(`module` / `endmodule`)를 이해한다.
- 출력 포트(`output`)를 선언하고 값을 할당하는 방법을 익힌다.
- 조합 논리(Combinational Logic)의 개념과 `assign` 문 사용법을 배운다.
- Basys3의 LED에 고정 패턴을 출력해 본다.

## 사용 주변장치
- **LED 16개**: `LD0` ~ `LD15`

## 동작 원리
이 예제는 입력 없이 LED에 **고정된 비트 패턴**을 출력합니다.

- `led[7:0]  = 8'b01010101` → LD0, LD2, LD4, LD6이 켜짐
- `led[15:8] = 8'b10000001` → LD8, LD15가 켜짐

`assign` 문은 연속 할당(continuous assignment)으로, 오른쪽 값이 왼쪽 출력에 항상 연결됩니다. 클럭이 필요 없는 순수 조합 논리입니다.

## 소스 파일
- `src/led_basic.v` : LED 고정 패턴 출력 모듈

```verilog
`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 01: LED Basic Output
// - Demonstrates simple combinational output to LEDs
// - Some LEDs are driven by constants, others by a small pattern
// ============================================================
module led_basic (
    output wire [15:0] led   // LD15..LD0
);

    // Turn on LD0, LD2, LD4, LD6 with a fixed pattern (0b0101_0101 on lower byte)
    // Turn on LD15 and LD8 to show upper-bit control
    assign led[7:0]   = 8'b0101_0101;
    assign led[15:8]  = 8'b1000_0001;

endmodule
```

- `constr/basys3_01_led_basic.xdc` : LED 핀 제약 파일

```xdc
## Basys3 LED Basic Constraints (Example 01)
## Only LED pins are used in this example.

## LEDs
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN V19 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN V13 IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
set_property -dict { PACKAGE_PIN V3  IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
set_property -dict { PACKAGE_PIN W3  IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
set_property -dict { PACKAGE_PIN U3  IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
set_property -dict { PACKAGE_PIN P3  IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
set_property -dict { PACKAGE_PIN N3  IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {led[15]}]

## Configuration options (optional but recommended)
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
```

- `sim/tb_led_basic.v` : 출력 패턴 확인용 테스트벤치

```verilog
`timescale 1ns / 1ps
// Testbench for Example 01: LED Basic Output
// Pure combinational module, so we just check the constant outputs.

module tb_led_basic;

    wire [15:0] led;

    // Instantiate the Unit Under Test (UUT)
    led_basic uut (
        .led(led)
    );

    initial begin
        $display("=== TB: led_basic ===");
        #10; // wait a little for signals to settle

        $display("led = %b (hex %h)", led, led);

        if (led === 16'b1000_0001_0101_0101)
            $display("PASS: LED pattern matches expected value.");
        else
            $display("FAIL: Expected 1000000101010101, got %b", led);

        #10;
        $finish;
    end

endmodule
```


## 핵심 코드 설명
```verilog
assign led[7:0]   = 8'b0101_0101; // 하위 8개 LED 패턴
assign led[15:8]  = 8'b1000_0001; // 상위 8개 LED 패턴
```
- `8'b...`는 8비트 이진 리터럴입니다.
- 각 비트가 1이면 해당 LED가 켜지고, 0이면 꺼집니다.

## Vivado 실습 절차
1. Vivado에서 새 RTL 프로젝트 생성
2. `src/led_basic.v`를 Design Source로 추가
3. `constr/basys3_01_led_basic.xdc`를 Constraints로 추가
4. Basys3 보드(또는 `xc7a35tcpg236-1`) 선택
5. (선택) `sim/tb_led_basic.v`로 Behavioral Simulation 실행
6. Synthesis → Implementation → Generate Bitstream
7. Hardware Manager로 보드에 프로그래밍

## 예상 결과
- LD0, LD2, LD4, LD6, LD8, LD15가 켜지고 나머지는 꺼집니다.

## 확장 실습
- 패턴을 바꿔서 자신의 이니셜/학번 비트를 표시해 보세요.
- `~`(NOT), `&`, `|` 연산을 사용해 다른 상수 패턴을 만들어 보세요.
