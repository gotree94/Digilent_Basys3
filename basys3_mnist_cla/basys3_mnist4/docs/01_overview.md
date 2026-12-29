# 01. 전체 흐름과 원리

## 1. 전체 흐름
    [PC]  Keras 학습(float) → TFLite int8 변환 → 가중치 추출 → C 기준 모델 검증
                                                               │ 같은 mnist_core.c
    [HLS]                                     mnist_ip.c (인터페이스) → RTL IP
    [Vivado]            MicroBlaze + UARTLite + GPIO + Timer + mnist_ip → bitstream, XSA
    [Vitis]             main_mb.c : 영상 수신 → SW 추론 / HW 추론 → 비교

## 2. 왜 이 순서인가
하드웨어에서 결과가 틀리면 원인 후보가 많습니다(학습, 양자화, 수식, HLS, 배선, 드라이버).
앞 단계를 **정답으로 고정**하고 한 단계씩 넘어가면 후보가 하나로 줄어듭니다.

| 비교 | 틀리면 원인 |
|---|---|
| TFLite ↔ C | 정수 수식, 가중치 추출 |
| C ↔ HLS C/RTL cosim | HLS 지시어, 인터페이스 |
| 보드 SW ↔ 보드 HW | 데이터 전송, 드라이버, 타이밍 |

## 3. 모델
    입력 784 (28x28) → Dense 32 + ReLU → Dense 10 → 가장 큰 값의 번호 = 인식 숫자
- 가중치: 784×32 + 32×10 = 25,408개(int8), bias 42개(int32)
- 곱셈-누산(MAC) 횟수도 25,408회
- 처음에는 작은 모델로 전체 경로를 완성하는 것이 목적입니다. 이후 CNN 으로 바꿉니다.
- softmax 는 크기 순서를 바꾸지 않으므로 하드웨어에서 생략하고 argmax 만 합니다.

## 4. int8 양자화
실수값과 정수값의 관계:

    real = scale × (q − zero_point)

- 입력: 0.0~1.0 을 -128~127 로. scale=1/255, zp=-128 → **q = pixel − 128**
- 가중치: zp=0 (대칭 양자화), scale 은 출력 뉴런마다 다를 수 있음
- bias: int32, scale = 입력 scale × 가중치 scale

Dense 한 개의 뉴런 계산:

    acc = bias + Σ (x_q[i] − x_zp) × w_q[i]           ← int32 정수 연산
    y_q = round(acc × M) + y_zp ,  M = s_x × s_w / s_y

M 은 1보다 작은 실수입니다. 실수 곱셈기를 쓰지 않기 위해 **정수 곱 + 시프트**로 바꿉니다.

    M ≈ mult / 2^31 × 2^shift          (mult: int32, shift: 보통 음수)
    y = (acc × mult + 2^(30−shift)) >> (31−shift)     ← 더하는 값은 반올림용

ReLU 는 "실수 0 미만을 0 으로" 이므로, 정수에서는 "y_zp 미만을 y_zp 로" 가 됩니다.
