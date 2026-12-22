# 01. 시스템 아키텍처와 신호 흐름

## 1. 전체 데이터 흐름

```text
MNIST dataset
    │
    ▼
PC / NumPy training (float MLP 784-32-10)
    │ model_float.npz
    ▼
INT8 quantization + header generation
    │ weights_int8.h / weights_scale.h
    ▼
Vitis HLS C model
    │ C Simulation → C Synthesis → RTL IP
    ▼
Vivado Block Design
    │ MicroBlaze + AXI BRAM Ctrl + TDP BRAM + MNIST HLS IP + UARTLite
    ▼
Vitis MicroBlaze firmware
    │ UART receives 784 pixel bytes
    ▼
BRAM Port A write → BRAM Port B read by HLS
    │
    ▼
HLS result register → UART output → PC
```

## 2. Basys3에서 MicroBlaze를 쓰는 이유

Basys3의 FPGA는 Artix-7 XC7A35T입니다. Zynq처럼 ARM Processing System이 내장되어 있지 않으므로, 보드 내부에서 펌웨어를 실행하려면 MicroBlaze soft processor를 Vivado에서 구성해야 합니다. 따라서 Zynq용 PS 설정은 사용하지 않습니다.

## 3. MLP 계산

입력은 28×28 = 784개 픽셀입니다.

- Layer 1: 784 입력 × 32 출력
- ReLU: 음수는 0으로 제한
- Layer 2: 32 입력 × 10 출력
- Argmax: 가장 큰 logit의 index가 0~9 예측 숫자

가중치는 INT8, 입력 픽셀은 UINT8, 누산은 INT32를 사용합니다. 학습은 PC에서 수행하며 FPGA는 추론만 합니다.

## 4. 인터페이스 구분

| 인터페이스 | 목적 | 연결 |
|---|---|---|
| `s_axi_CTRL` | start/done 및 result 제어 | MicroBlaze AXI |
| `image` ap_memory | 784-byte 이미지 읽기 | TDP BRAM Port B |
| UARTLite | PC와 명령/이미지/결과 교환 | Basys3 USB-UART |

HLS `ap_memory`와 AXI BRAM Controller는 서로 다른 프로토콜입니다. AXI BRAM Controller의 AXI Slave 포트에 HLS `image`를 직접 연결하지 마세요. BRAM의 반대쪽 native port를 이용합니다.

## 5. BRAM 충돌 방지

펌웨어가 이미지 784바이트를 쓴 뒤 HLS start를 assert합니다. HLS done을 확인할 때까지 MicroBlaze는 같은 영역을 수정하지 않습니다. 이 순서를 지켜야 dual-port BRAM의 동시 접근 충돌을 피할 수 있습니다.

## 6. 처리량/자원 기대치

이 MLP의 첫 계층은 784×32 = 25,088 MAC, 두 번째 계층은 32×10 = 320 MAC입니다. 소형 FPGA이므로 전체를 완전 병렬화하지 않고 루프를 시간 분할합니다. 실제 DSP/LUT/BRAM 사용량과 latency는 HLS synthesis report가 최종 기준입니다. `PIPELINE` pragma가 있다고 모든 MAC이 한 사이클에 끝나는 것은 아닙니다.
