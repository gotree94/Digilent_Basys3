# Basys3용 소형 AXI VGA 결과 표시 IP

## 1. 개요 및 리소스

프레임버퍼/BRAM/폰트 ROM 없이, **7-segment 모양의 큰 숫자(0~9)** 하나를 VGA 화면(640x480@60Hz) 중앙에 크게 표시하는 **AXI4-Lite 주변장치**다.

| 항목 | 값 (Vivado 2022.2, `xc7a35tcpg236-1` 합성 확인) |
|---|---|
| Slice LUTs | 128 (Basys3의 0.62%) |
| Slice Registers | 192 (0.46%) |
| BRAM / DSP | 0 / 0 |
| 해상도 / 클럭 | 640x480@60Hz, 입력 클럭 100MHz(남은 25MHz 픽셀 인에이블 사용) |
| 표시 내용 | 숫자 0~9 (7-seg 스타일), 10~15 값은 공백 |

- 시뮬레이션(Vivado xsim): AXI-Lite 읽기/쓰기, 숫자 0~F 변경, 픽셀 렌더링 PASS 확인 완료.
- 기존 `main_mb.c`는 7-seg IP 주소에 값을 쓰듯, 이 IP에도 **숫자 하나(4bit)만 쓰면 화면이 자동으로 다시 그려진다.** CPU 부하가 거의 없다.

## 2. 추가/변경된 파일

| 파일 | 설명 |
|---|---|
| `vivado/rtl/axi_vga_result.v` | AXI4-Lite VGA IP RTL (Verilog) |
| `vivado/package_axi_vga_result.tcl` | IP Catalog용 패키지 생성 스크립트 (실행 시 `build/ip_axi_vga_result` 생성) |
| `vivado/basys3_mnist_vga.xdc` | **7-seg + VGA 통합 제약 파일** (`basys3_sevenseg.xdc`와 중복 적용하지 말 것) |
| `src/vga_result.h` | MicroBlaze용 간단 MMIO 제어 헤더 (`xil_io.h` 사용) |
| `src/main_mb.c` | VGA가 Block Design에 있으면(`XPAR_AXI_VGA_RESULT_0_BASEADDR` 정의 시) 자동으로 결과 숫자를 VGA에도 출력하도록 수정 |
| `build/ip_axi_vga_result/` | 스크립트 실행 결과 생성된 패키지 IP (즉시 사용 가능) |

## 3. 레지스터 맵

| 오프셋 | 이름 | 설명 |
|---|---|---|
| `0x00` | `CTRL` | bit0 = enable(1: 표시, 0: 배경만), bit1 = 색 반전 |
| `0x04` | `DIGIT` | bit[3:0] = 표시 숫자(0~9), 그 외 값 = 공백(테두리만 표시) |
| `0x08` | `FG_COLOR` | 전경색 RGB444 (`[11:8]`=R, `[7:4]`=G, `[3:0]`=B), 기본 `0x0F0`(초록) |
| `0x0C` | `BG_COLOR` | 배경색 RGB444, 기본 `0x000`(검정) |

- MicroBlaze에서 화면 테두리(4px)도 전경색으로 그려 모니터 연결/타이밍이 정상인지 바로 알 수 있다.

## 4. Vivado 하드웨어 연결 절차

### 1) IP Catalog에 등록
1. Vivado GUI: **Tools -> Settings -> IP -> Repository**
2. `build/ip_axi_vga_result` 폴더를 **Add Repository**로 추가
   - 이미 스크립트로 `build/ip_axi_vga_result`를 만들어 두었다. 없으면 Tcl Console에서 `source vivado/package_axi_vga_result.tcl` 실행.

### 2) Block Design에 추가
1. Block Design에서 **Add IP** -> `AXI VGA MNIST Result` 검색 후 배치 (`axi_vga_result_0`)
2. `S_AXI`는 MicroBlaze AXI 인터커넥트(`microblaze_0_axi_periph` 등)에 연결. `Run Connection Automation` 사용 가능.
3. `aclk`는 **100MHz 클럭**, `aresetn`은 **Peripheral AreSetn**에 연결 (기본 자동 연결).
4. VGA 핀 5개를 각각 우클릭 -> **Make External**:
   - `hsync` -> 외부 포트명 `hsync`
   - `vsync` -> 외부 포트명 `vsync`
   - `vga_r` -> 외부 포트명 `vga_r` (`[3:0]`)
   - `vga_g` -> 외부 포트명 `vga_g` (`[3:0]`)
   - `vga_b` -> 외부 포트명 `vga_b` (`[3:0]`)
   - 외부 포트 이름이 `vga_r` 등으로 되어 있어야 아래 XDC와 이름이 맞는다.
5. Address Editor에서 `axi_vga_result_0` 주소 할당 (Auto Assign Address; 인스턴스명을 `axi_vga_result_0`로 유지하면 `XPAR_AXI_VGA_RESULT_0_BASEADDR`가 생성됨).
6. 제약 파일: 기존 `basys3_sevenseg.xdc`를 제거하고 **`vivado/basys3_mnist_vga.xdc`**만 넣는다 (두 XDC 동시 적용 시 7-seg 핀 중복 오류 발생).
7. Bitstream 생성 -> Export Hardware(XSA) -> Vitis Platform/BSP 업데이트.

## 5. Vitis 소프트웨어 적용

1. `src/main_mb.c`와 **`src/vga_result.h`**를 Vitis 애플리케이션 소스 폴더(`src/`)에 함께 복사.
2. `main_mb.c`는 `xparameters.h`에 `XPAR_AXI_VGA_RESULT_0_BASEADDR`가 정의되어 있으면:
   - 시작 시 `vga_result_init()` 호출(녹색 숫자, 검은 배경, 표시 활성)
   - 예측 결과를 `show_digit(d)` 안에서 7-seg와 함께 VGA에 출력
3. IP를 넣지 않았다면 기존과 동일하게 동작한다 (`VGA_EN 0`으로 컴파일되어 VGA 레지스터를 건드리지 않음).

수동으로 색이나 표시 상태를 바꾸고 싶으면 `vga_result.h` 함수를 사용:

```c
#include "vga_result.h"

uint32_t base = XPAR_AXI_VGA_RESULT_0_BASEADDR;
vga_result_init(base);
vga_result_set_colors(base, VGA_RGB444(15, 0, 0), VGA_RGB444(0, 0, 4)); // 빨간 숫자, 어두운 파랑 배경
vga_result_show_digit(base, 7);                                          // 숫자 7 표시
```

## 6. 확장 여지 (지금은 넣지 않음)
- 요구되는 LUT 예산을 훌륭하게 지키기 위해 입력 영상(28x28)이나 10개 클래스 바 전체는 그리지 않았다.
- 나중에 필요하면 16x16 미니 타일 2~4개 정도를 추가해도 BRAM 없이 수백 LUT 수준에서 유지할 수 있다.
