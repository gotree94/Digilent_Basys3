# mnist_core.c 코드 설명

MNIST 손글씨 숫자 인식을 위한 INT8 양자화 신경망 추론 코드입니다.

28×28 크기의 손글씨 이미지를 입력받아 두 개의 완전연결층(Fully Connected Layer)을 거쳐 숫자 0~9 중 하나를 판별합니다. Vitis HLS를 이용하여 FPGA 하드웨어로 변환할 수 있도록 작성된 구조입니다.

![](08_mnist_core_code-001.png)

![](08_mnist_core_code-002.png)

## 1. 이 파일의 역할
28x28 손글씨 영상(int8 784개)을 받아 숫자 0~9의 점수 10개를 계산합니다.
정수 연산만 사용하며 PC, Vitis HLS, MicroBlaze 에서 **같은 파일**을 씁니다.

    in[784] ─→ [1층: W1, B1, ReLU] ─→ hid[32] ─→ [2층: W2, B2] ─→ out[10] ─→ argmax ─→ 숫자

| 함수 | 역할 | 공개 범위 |
|---|---|---|
| requant() | int32 누적값의 배율 조정 | 파일 내부 (static) |
| clamp() | 하한~127 로 제한 | 파일 내부 (static) |
| mnist_infer() | 2개 층 추론 | 외부 |
| mnist_argmax() | 가장 큰 점수의 번호 | 외부 |

## 2. 헤더와 상수
    #include "mnist_core.h"      // N_IN=784, N_HID=32, N_OUT=10, 함수 선언
    #include "model_weights.h"   // 03_export_weights.py 가 만든 값

| 이름 | 형식, 크기 | 의미 |
|---|---|---|
| W1, W2 | int8, 25088 / 320 | 가중치 |
| B1, B2 | int32, 32 / 10 | bias |
| M1, M2 | int32, 32 / 10 | 배율의 정수 부분 (mult) |
| S1, S2 | int8, 32 / 10 | 배율의 시프트 값 (shift) |
| IN1_ZP, IN2_ZP | 상수 | 각 층 입력의 zero point |
| OUT1_ZP, OUT2_ZP | 상수 | 각 층 출력의 zero point |

양자화에서 실수값과 정수값의 관계는 `real = scale × (q − zero_point)` 입니다.

## 3. requant() : 재양자화
    int total = 31 - shift;
    int64_t round = (int64_t)1 << (total - 1);
    return (int32_t)(((int64_t)acc * mult + round) >> total);

곱-누산 결과 acc 는 큰 int32 값입니다. 다음 층에 넘기려면 int8 범위에 맞게 줄여야 합니다.
줄이는 배율 M 은 1보다 작은 실수이므로 정수 곱과 시프트로 대신합니다.

    M ≈ mult × 2^shift / 2^31      →     결과 = acc × mult / 2^(31 − shift)

| 줄 | 설명 |
|---|---|
| `total = 31 - shift` | 오른쪽으로 밀 비트 수. shift 가 -8 이면 39 |
| `round = 1 << (total-1)` | 나누는 수의 절반. 더한 뒤 밀면 반올림 |
| `(int64_t)acc * mult` | 64비트 곱. 형변환이 없으면 32비트에서 넘침 |

### 계산 예
mult = 1518500250, shift = -8 이면 M 은 약 0.002762 입니다.

| acc | acc × M | requant 결과 | +(-128) | clamp 후 |
|---|---|---|---|---|
| 12345 | 34.1 | 34 | -94 | -94 |
| -5000 | -13.8 | -14 | -142 | -128 |

## 4. clamp() : 범위 제한
    if (v < lo)  v = lo;
    if (v > 127) v = 127;

int8 로 바꾸기 전에 범위를 제한합니다. 제한 없이 형변환하면 큰 양수가 음수로 바뀔 수 있습니다.
- 1층: `lo = OUT1_ZP`. 정수 zero point 는 실수 0 이므로 **ReLU 가 함께 처리**됩니다.
- 2층: `lo = -128`. 활성화 함수가 없어 int8 범위만 지킵니다.

## 5. mnist_infer()
### 5.1 1층 (784 → 32)
    for (int j = 0; j < N_HID; j++) {          // 뉴런 32개
        int32_t acc = B1[j];                   // bias 로 시작
        for (int i = 0; i < N_IN; i++)         // 입력 784개
            acc += ((int32_t)in[i] - IN1_ZP) * W1[j * N_IN + i];
        hid[j] = clamp(requant(acc, M1[j], S1[j]) + OUT1_ZP, OUT1_ZP);
    }

- `in[i] - IN1_ZP` : IN1_ZP 가 -128 이므로 0~255 의 원래 픽셀값이 됩니다.
- `W1[j * N_IN + i]` : 2차원 가중치 [32][784] 를 1차원으로 저장한 것입니다.
  j 번째 뉴런의 가중치는 `j*784` 번지부터 784개입니다.
- 누산 크기: 절댓값이 784 × 255 × 128 = 25,589,760 을 넘지 않아 int32 로 충분합니다(bias 별도).

### 5.2 2층 (32 → 10)
구조는 같고 입력이 `hid`, 가중치가 `W2[k * N_HID + j]` 입니다.
출력 out[k] 는 숫자 k 의 점수(logit)입니다. 확률이 아니며, softmax 는 순서를 바꾸지 않아 생략합니다.

## 6. mnist_argmax()
    int best = 0;
    for (int k = 1; k < N_OUT; k++)
        if (v[k] > v[best]) best = k;

가장 큰 점수의 번호가 인식 결과입니다. `>` 를 쓰므로 점수가 같으면 앞 번호를 고릅니다.

## 7. HLS 관점
| 코드 | 의미 |
|---|---|
| `L1_NEURON:`, `L1_MAC:` | 루프 라벨. 합성 보고서에서 구분하는 이름 |
| `#pragma HLS PIPELINE II=1` | 매 클럭 새 곱-누산 1회를 시작하도록 요청 |
| `static const` 배열 (model_weights.h) | 가중치 ROM 으로 구현 |

- 곱-누산 횟수는 1층 25,088회 + 2층 320회 = 25,408회입니다.
  II=1 이 달성되면 지연은 이 값보다 조금 큰 수준으로 예상됩니다. **실제 값은 합성 보고서에서 확인**하세요.
- II=1 은 요청이며 항상 보장되지 않습니다. 보고서의 II 열을 확인합니다.
- gcc 는 `#pragma HLS` 를 무시합니다.

## 8. 확인 문제
1. `(int64_t)` 형변환을 지우면 어떤 입력에서 틀리는가?
2. 1층의 `lo` 를 -128 이 아닌 다른 zero point 로 바꿔야 하는 경우는 언제인가?
3. N_HID 를 64 로 늘리면 곱-누산 횟수와 W1 크기는 얼마인가?
