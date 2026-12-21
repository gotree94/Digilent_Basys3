# Basys3 Advanced 예제 모음 (Basys3_advanc)

이 폴더는 `Basys3_adv`에 포함된 Digilent Basys3 고급 데모 프로젝트 4개를 **학습/실습용으로 다시 정리한 자료**입니다.  
각 프로젝트별로 소스, 제약파일(XDC), (가능한 경우) 테스트벤치를 분리하고, 따라 하면서 이해할 수 있도록 한글 마크다운 설명을 제공합니다.

## 대상 보드
- **Board**: Digilent Basys3
- **FPGA**: Xilinx Artix-7 XC7A35T-1CPG236C
- **System Clock**: 100 MHz (`W5`)
- **Tool**: Xilinx Vivado (RTL Project)

## 프로젝트 목록

| No. | 프로젝트 | 언어 | 핵심 주제 | 주요 주변장치 |
|---:|---|---|---|---|
| 01 | [01_stopwatch_reaction_game](./01_stopwatch_reaction_game/README.md) | Verilog / SystemVerilog | FSM, 디바운스, BCD 카운터, 7세그먼트 스캔, 반응속도 게임 | BTN, LED, 7-SEG |
| 02 | [02_abacus_calculator](./02_abacus_calculator/README.md) | Verilog | 스위치 기반 사칙연산(+, -, ×, ÷), BCD 변환, 7세그먼트 표시 | SW, BTN, LED, 7-SEG |
| 03 | [03_gpio_demo_vga_uart](./03_gpio_demo_vga_uart/README.md) | VHDL | GPIO 통합 데모, UART TX, VGA 출력, PS/2 마우스 | SW, BTN, LED, 7-SEG, UART, VGA, USB-HID |
| 04 | [04_ps2_keyboard_uart](./04_ps2_keyboard_uart/README.md) | Verilog | PS/2 키보드 스캔코드 수신, ASCII 변환, UART 전송 | PS/2, UART |

## 폴더 구조

```text
Basys3_advanc/
├── README.md
├── 01_stopwatch_reaction_game/
│   ├── README.md
│   ├── src/                      # 원본 소스 (Verilog/SystemVerilog)
│   ├── constr/                   # Basys3 XDC
│   └── sim/                      # 테스트벤치
├── 02_abacus_calculator/
│   ├── README.md
│   ├── src/
│   └── constr/
├── 03_gpio_demo_vga_uart/
│   ├── README.md
│   ├── src/
│   └── constr/
└── 04_ps2_keyboard_uart/
    ├── README.md
    ├── src/
    └── constr/
```

## Vivado에서 공통으로 여는 방법

1. **Create Project** → RTL Project 생성
2. 프로젝트에 맞는 `src/` 파일 추가
   - 01: `*.v` + `timer_fsm_sv.sv` (SystemVerilog 포함)
   - 02: `*.v`
   - 03: `*.vhd` (VHDL)
   - 04: `*.v`
3. `constr/*.xdc` 추가
4. Part/Board에서 **Basys3** (`xc7a35tcpg236-1`) 선택
5. Top module 확인 (자동 인식이 다르면 `Set as Top`)
6. Simulation Sources에 `sim/*.v`(있는 경우) 추가 후 Behavioral Simulation 실행
7. Synthesis → Implementation → Generate Bitstream → Program Device

## 학습 포인트 요약

### 01. Stopwatch / Reaction Game
- 100MHz 클럭을 1kHz/10Hz 스트로브로 분주
- 버튼 디바운서 재사용(모듈화)
- BCD 카운터(0.1초 단위) + 7세그먼트 멀티플렉싱
- FSM으로 IDLE/RUNNING/BLINKING/RESTART/FAIL 상태 제어
- LED 게이지(업/다운 카운터)로 반응 시간 피드백

### 02. Abacus Calculator
- 스위치 16비트를 두 피연산자(A,B)로 분할
- 버튼으로 연산 선택(+, -, ×, ÷/나머지)
- 이진 결과를 BCD로 변환해 7세그먼트에 표시
- 스크롤/표시 모듈을 통한 결과 출력

### 03. GPIO Demo (VGA/UART/Mouse)
- 스위치-LED 직접 연결 + 버튼 디바운스
- 7세그먼트 카운트/블랭킹
- UART TX 상태머신으로 문자열 전송
- VGA 타이밍 생성 + PS/2 마우스 커서 표시
- 여러 주변장치를 하나의 탑 모듈에 통합

### 04. PS/2 Keyboard + UART
- PS/2 클럭/데이터 수신(PS2Receiver)
- 스캔코드(키코드) 처리 및 ASCII(HEX 문자열) 변환
- UART TX 버퍼 제어로 PC 터미널에 출력

## 참고 사항
- `src/`의 소스는 원본 프로젝트의 동작을 유지하기 위해 **원본 로직을 기준**으로 정리했습니다.
- 일부 원본 프로젝트는 Vivado 프로젝트 산출물(`hw.runs`, `.cache` 등)이 많아, 본 폴더에서는 **학습에 필요한 소스/제약/테스트벤치/설명서 중심**으로 재구성했습니다.
- 03(GPIO)와 04(Keyboard)는 원본에 별도 시뮬레이션 TB가 없어서, README에 동작 원리와 모듈별 설명/핵심 코드 코멘트를 중심으로 정리했습니다.

## 추천 학습 순서
1. `Basys3_basic` (기초) 완료
2. `01_stopwatch_reaction_game` (FSM + 타이밍 + 디스플레이 통합)
3. `02_abacus_calculator` (연산/데이터패스 + 표시)
4. `04_ps2_keyboard_uart` (직렬 프로토콜 기초: PS/2, UART)
5. `03_gpio_demo_vga_uart` (복합 시스템 통합)
