# Vivado 2022.2 설계 메모

## IP 구성

- MicroBlaze
- Local Memory (MicroBlaze LMB BRAM)
- AXI Interconnect 또는 SmartConnect
- AXI UARTLite
- AXI BRAM Controller
- Block Memory Generator: True Dual Port RAM, 1K × 8 이상
- HLS `mnist_mlp` IP
- Clocking Wizard (Basys3 100 MHz) 또는 보드 기본 클럭
- Processor System Reset

## BRAM 연결

1. Block Memory Generator를 True Dual Port RAM으로 설정합니다.
2. Port A를 AXI BRAM Controller의 BRAM 포트에 연결합니다.
3. Port B는 HLS `image` 포트에 연결합니다.
4. HLS 포트는 `image_address0`, `image_ce0`, `image_q0` 등 실제 생성된 RTL 포트명을 기준으로 연결합니다.
5. HLS가 읽기 전용이므로 `image_we0` 및 `image_d0`는 사용하지 않거나 IP 포트 폭/구성에 맞게 비활성 처리합니다.
6. Port B의 read latency 설정과 HLS가 생성한 ap_memory 프로토콜의 요구사항을 일치시킵니다.

**중요:** HLS `ap_memory` 포트는 address/ce/we/d/q의 실제 폭 및 포트 이름이 HLS 버전/인터페이스 옵션에 따라 다를 수 있습니다. Export RTL의 `mnist_mlp.v`와 component.xml을 확인하고 연결하세요. 주소를 단순히 784 바이트로 연결하면 주소 폭/데이터 폭 mismatch가 날 수 있습니다.

## 권장 메모리 설정

- Width: 8 bits
- Depth: 1024 words (주소 0..1023)
- Read width: 8
- Write width: 8
- Port A: AXI BRAM Controller
- Port B: HLS image read interface

AXI BRAM Controller의 데이터 폭을 32-bit로 설정한 경우, MicroBlaze에서 `Xil_Out8`가 지원되는지 확인하세요. BRAM controller의 byte-enable / narrow access 설정에 따라 byte store가 처리됩니다. 가장 단순한 대안은 펌웨어에서 32-bit word packing을 구현하는 것입니다.

## UART 핀

Basys3의 USB-UART 회로는 FPGA의 UART RX/TX 핀에 연결됩니다. Digilent Basys3 master XDC에서 UART RX/TX 핀 이름을 확인하고, AXI Uartlite의 외부 `rx`/`tx` 포트를 top-level로 externalize 한 뒤 XDC를 적용하세요. 이 문서의 XDC는 프로젝트 생성/핀 제약 예시이며, 실제 보드 리비전의 Digilent master XDC를 최종 기준으로 사용하세요.

## 주소

Address Editor에서 다음 주소 범위를 자동 할당하고 Validate Design을 수행합니다.

- MicroBlaze local memory
- AXI UARTLite
- AXI BRAM Controller
- HLS `s_axi_CTRL`

`vitis/src/main.c`의 `xparameters.h` 매크로는 실제 인스턴스 이름에 따라 달라집니다. 이름을 바꾸면 펌웨어의 매크로도 바뀝니다.
