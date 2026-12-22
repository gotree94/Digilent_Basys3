# 05. Vitis 2022.2 펌웨어 및 UART 데모

## 1. Platform 생성

1. Vitis 2022.2 실행
2. Create Platform Component
3. Hardware Design: Vivado에서 export한 XSA
4. Processor: MicroBlaze
5. OS: standalone
6. Domain: standalone
7. Build platform

## 2. Application 생성

1. Create Application Component
2. Platform: 위에서 만든 platform
3. Processor: MicroBlaze
4. Domain: standalone
5. Template: Empty Application
6. `vitis/src/main.c`를 application source에 복사
7. Build

## 3. 주소 매크로 확인

`xparameters.h`에서 실제로 생성된 매크로를 확인합니다.

- HLS control base address
- AXI BRAM Controller base address
- UARTLite base address 및 device ID

Vivado 인스턴스 이름이 다르면 매크로 이름도 달라집니다. 컴파일 오류가 나면 `#error` 줄을 제거하는 방식으로 우회하지 말고 실제 매크로를 확인해 코드의 이름을 맞춥니다.

## 4. HLS result register offset

HLS AXI-Lite register map은 HLS가 생성한 `xmnist_mlp_hw.h` 또는 IP driver header를 확인해야 합니다. `main.c`의 `HLS_RESULT`는 예시 offset이며, 생성된 header의 result register offset으로 바꾸세요. 결과가 잘못되면 가장 먼저 이 offset을 의심하세요.

## 5. UART 프로토콜

PC가 UART로 다음 순서로 전송합니다.

1. ASCII `I` 한 바이트
2. 784개 픽셀 바이트 (28×28, row-major, 0..255)
3. FPGA가 `PRED n\r\n`을 반환

`?`를 보내면 `READY` 응답을 받습니다. Baud rate는 AXI Uartlite IP 설정과 PC serial port 설정을 동일하게 맞춥니다. 예: 115200, 8 data bits, no parity, 1 stop bit.

## 6. 보드 연결/실행

1. Basys3를 USB로 PC에 연결
2. 장치 관리자에서 Digilent USB-UART COM port 확인
3. Vivado Hardware Manager에서 bitstream program
4. Vitis에서 ELF를 MicroBlaze에 download/run
5. Serial terminal로 `?` 전송 → `READY` 확인
6. Python sender 또는 serial terminal로 이미지 패킷 전송

현재 `main.c`는 bare-metal 예제 골격입니다. HLS register offset과 BRAM native port timing을 실제 생성 IP에 맞춰 검증한 뒤 사용하세요.

## 7. UART 통신의 주의점

AXI Uartlite의 RX FIFO는 크기가 제한되어 있습니다. 펌웨어가 blocking 방식으로 784바이트를 받으므로 PC에서 데이터를 보내는 동안 펌웨어가 수신을 계속 처리해야 합니다. FIFO overflow가 발생하면 이미지가 깨집니다. 먼저 낮은 baud rate로 시험하고, 필요하면 PC sender에서 chunk 단위 전송과 ACK/flow-control을 추가하세요.
