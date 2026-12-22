# 01. 개념 및 시스템 아키텍처

## 1. "Basys3에서 NPU"의 의미

Basys3는 Xilinx Artix-7(XC7A35T) 기반의 소형 FPGA 보드입니다. Zynq처럼 ARM CPU가 내장되어 있지 않으므로, 일반적인 NPU 개발 흐름과는 몇 가지 차이가 있습니다.

| 구분 | Zynq 기반 | Basys3 |
|---|---|---|
| CPU | PS(ARM) 내장 | MicroBlaze 소프트CPU |
| 메모리 | DDR 내장/외장 흔함 | 외부 DDR 없음(기본) |
| NPU 구현 | PS+PL 오프로딩 | PL에 추론 IP + MicroBlaze 제어 |
| 학습 | PC/GPU | PC에서 수행 |
| 추론 | PL 가속 | PL 가속 |

따라서 이 프로젝트의 목표는 다음과 같습니다.

> **PC에서 학습한 MNIST MLP를 INT8로 양자화하고, Vitis HLS로 만든 추론 IP를 Basys3 PL에 구현한 뒤, MicroBlaze 펌웨어가 이미지와 결과를 주고받는 소형 NPU 데모**

## 2. 왜 MLP인가?

MNIST는 28×28 흑백 이미지(784픽셀)를 0~9로 분류하는 문제입니다. CNN이 더 높은 정확도를 내지만, Basys3에서는 다음 이유로 MLP가 적합합니다.

- 연산이 행렬곱 + ReLU + argmax로 단순
- 가중치 저장 구조가평탄(flat array)이라 BRAM 매핑이 쉬움
- 라인 버퍼/패딩/풀링 등 CNN 특유의 복잡한 메모리 접근이 없음
- HLS 파이프라인 설계와 정량화 효과를 배우기 좋음

이 템플릿은 **784-32-10 MLP**를 사용합니다.

## 3. 전체 데이터 흐름

```
[PC] MNIST 학습 / INT8 양자화 / 가중치 헤더 생성
        │
        │  weights_int8.h, test_samples.h
        ▼
[Vitis HLS 2022.2] mnist_mlp C++ → RTL IP
        │
        │  s_axilite(제어/결과), bram(image)
        ▼
[Vivado 2022.2] MicroBlaze + AXI BRAM Ctrl + HLS IP + UART/GPIO
        │
        │  bitstream + XSA
        ▼
[Vitis 2022.2] main.c
        │
        ├─ UART/메모리에 784바이트 이미지 저장
        ├─ HLS IP start
        ├─ done 폴링
        └─ pred(0~9)를 UART/7-seg/LED로 출력
```

## 4. 계층별 역할

### 4-1. 호스트 PC (학습/양자화)
- PyTorch/NumPy로 MLP 학습
- 가중치를 int8로 양자화
- 고정소수점 스케일 계산
- HLS용 C 헤더 자동 생성

### 4-2. HLS IP (추론 가속)
- Layer1: `784 → 32` 매트릭스-벡터 곱 + ReLU
- Layer2: `32 → 10` 매트릭스-벡터 곱 + argmax
- 정수 연산만 사용 (`int8 * uint8 → int32 누적`)
- `ap_ctrl_hs` 방식의 start/done 제어

### 4-3. Vivado 하드웨어
- MicroBlaze가 AXI-Lite로 HLS IP 제어
- AXI BRAM Controller가 입력 이미지 버퍼에 접근
- AXI Timer로 추론 사이클 측정(선택)

### 4-4. Vitis 펌웨어
- 이미지 수신/기록
- 추론 트리거
- 결과 출력 및 데모 시나리오 제어

## 5. 자원 추정 (개념적)

가중치 크기:
- W1: 784 × 32 = 25,088 bytes (int8)
- B1: 32 × 4 = 128 bytes (int32)
- W2: 32 × 10 = 320 bytes (int8)
- B2: 10 × 4 = 40 bytes (int32)
- 입력 이미지: 784 bytes

총합은 약 26KB 수준으로 Basys3 BRAM에 충분히 들어갑니다.

연산량:
- Layer1: 784 × 32 = 25,088 MAC
- Layer2: 32 × 10 = 320 MAC

Basys3 DSP 90개를 모두 병렬로 쓰면 이론적으로 빠르지만, 이 템플릿은 자원/타이밍 여유를 위해 루프를 시간 분할합니다. FPGA에서 "가속기"의 본질은 **연산을 전용 회로로 수행**하는 것이지, 반드시 모든 MAC을 한 클럭에 병렬화하는 것이 아닙니다.

## 6. 왜 BRAM + AXI-Lite 조합인가?

MNIST 입력은 784바이트로 작습니다. 그러나 784개의 값을 AXI-Lite 레지스터로 하나씩 쓰는 것은 비효율적입니다. 반면 BRAM 인터페이스를 쓰면 다음 이점이 있습니다.

- MicroBlaze가 AXI BRAM Controller로 이미지 전체를 메모리처럼 기록
- HLS IP는 BRAM 포트에서 직접 데이터를 읽음
- Vivado에서 데이터 경로와 제어 경로가 명확히 분리됨

제어/결과는 작으므로 AXI-Lite가 적합합니다.

## 7. "NPU다운" 구현을 위한 조건

이 프로젝트를 단순 "행렬곱 예제"가 아니라 MNIST NPU로 부르기 위해 다음 요소를 포함합니다.

1. 실제 학습된 가중치 사용
2. 양자화된 정수 연산 경로
3. 추론 전용 데이터 흐름(입력 → MAC → 활성화 → 출력)
4. 예측 결과(0~9)를 사용자에게 출력
5. 추론 지연/사이클 측정 가능

## 8. 한계와 현실적인 기대치

- Basys3에서 실시간 고FPS 영상 처리에는 적합하지 않음
- 학습은 불가능(추론만 가능)
- LeNet급 CNN 전체 구현은 자원/설계 난이도 때문에 권장하지 않음
- 정확도는 모델/양자화 방식에 따라 달라짐

목표는 "정확히 추론되고, 하드웨어 가속 구조를 이해하는 것"입니다.
