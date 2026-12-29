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

---

# MNIST INT8 추론 코드 상세 분석

## 1. 개요

이 코드는 Vitis HLS를 이용한 MNIST 손글씨 숫자 인식용 2층 완전연결
신경망입니다. 28×28 입력을 받아 32개 은닉 뉴런과 10개 출력 뉴런을
계산합니다. 원본의 깨진 한글 주석은 정상적인 UTF-8 한글로 복원했습니다.

<figure>
<img src="mnist_pipeline.svg" alt="신경망 처리 흐름" />
<figcaption aria-hidden="true">신경망 처리 흐름</figcaption>
</figure>

| 구분            | 크기 | 자료형  |
|-----------------|-----:|---------|
| 입력            |  784 | int8_t  |
| 은닉층          |   32 | int8_t  |
| 출력            |   10 | int8_t  |
| 누산기          |    1 | int32_t |
| 재양자화 중간값 |    1 | int64_t |

## 2. 재양자화 함수 requant()

``` c
static int32_t requant(int32_t acc, int32_t mult, int shift)
{
    int total = 31 - shift;
    int64_t round = (int64_t)1 << (total - 1);
    return (int32_t)(((int64_t)acc * mult + round) >> total);
}
```

`acc`는 누산 결과, `mult`는 정수 양자화 배율, `shift`는 시프트
보정값입니다. 부동소수점 배율을 정수 곱셈과 시프트로 근사합니다.

``` text
result ≈ acc × mult / 2^(31 - shift)
```

`round`는 반올림 보정값입니다. 원본 구현은 음수에 대해서 양수 방향의
동률 처리를 하므로 모델 변환기의 기준 구현과 일치하는지 확인해야 합니다.
이 구현에서 `total`은 1~63 범위여야 합니다.

## 3. clamp() 함수

``` c
static int8_t clamp(int32_t v, int32_t lo)
{
    if (v < lo) v = lo;
    if (v > 127) v = 127;
    return (int8_t)v;
}
```

상한은 127이며 하한은 인자로 지정합니다.

- 1층: OUT1_ZP ~ 127 (양자화된 ReLU)
- 2층: -128 ~ 127 (일반 INT8 포화)

ReLU는 실제값 0 미만을 0으로 만드는 함수이므로 양자화 영역에서는 실제
0에 해당하는 zero point를 하한으로 사용합니다.

## 4. 1층: 784 → 32

``` c
for (int j = 0; j < N_HID; j++) {
    int32_t acc = B1[j];
    for (int i = 0; i < N_IN; i++) {
#pragma HLS PIPELINE II=1
        acc += ((int32_t)in[i] - IN1_ZP)
             * W1[j * N_IN + i];
    }
    hid[j] = clamp(
        requant(acc, M1[j], S1[j]) + OUT1_ZP,
        OUT1_ZP);
}
```

각 은닉 뉴런의 가중치와 입력을 곱해 누산합니다. 입력 zero point를 빼고
bias를 초기값으로 사용합니다.

- 은닉 뉴런 수: 32
- 뉴런당 MAC: 784
- 총 MAC: 25,088

## 5. 2층: 32 → 10

``` c
for (int k = 0; k < N_OUT; k++) {
    int32_t acc = B2[k];
    for (int j = 0; j < N_HID; j++) {
#pragma HLS PIPELINE II=1
        acc += ((int32_t)hid[j] - IN2_ZP)
             * W2[k * N_HID + j];
    }
    out[k] = clamp(
        requant(acc, M2[k], S2[k]) + OUT2_ZP,
        -128);
}
```

출력층에서는 ReLU를 적용하지 않습니다. 음수 로짓을 보존해야 숫자별 점수
비교가 가능합니다.

- 출력 뉴런 수: 10
- 뉴런당 MAC: 32
- 총 MAC: 320

## 6. argmax() 함수

``` c
int mnist_argmax(const int8_t v[N_OUT])
{
    int best = 0;
    for (int k = 1; k < N_OUT; k++)
        if (v[k] > v[best]) best = k;
    return best;
}
```

가장 큰 출력값의 인덱스를 반환합니다. 동일한 최댓값이 여러 개면 첫 번째
인덱스를 선택합니다.

예시 출력:

| 숫자 | 점수 |
|-----:|-----:|
|    0 |  -42 |
|    1 |  -35 |
|    2 |  -50 |
|    3 |  -38 |
|    4 |  -20 |
|    5 |  -15 |
|    6 |  -45 |
|    7 |  110 |
|    8 |  -30 |
|    9 |  -40 |

예측 결과: **7**. 이 값은 설명용 가상 데이터이며 실제 모델 추론 결과가
아닙니다.

## 7. 전체 코드 (한글 주석 복원)

``` c
#include "mnist_core.h"
#include "model_weights.h"

/* int32 누산값을 정수 배율과 시프트로 재양자화 */
static int32_t requant(int32_t acc, int32_t mult, int shift)
{
    int total = 31 - shift;
    int64_t round = (int64_t)1 << (total - 1);
    return (int32_t)(((int64_t)acc * mult + round) >> total);
}

/* 출력값을 지정된 하한과 INT8 상한으로 제한 */
static int8_t clamp(int32_t v, int32_t lo)
{
    if (v < lo)  v = lo;
    if (v > 127) v = 127;
    return (int8_t)v;
}

void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT])
{
    int8_t hid[N_HID];

    /* 1층: 784 -> 32, ReLU */
    L1_NEURON: for (int j = 0; j < N_HID; j++) {
        int32_t acc = B1[j];
        L1_MAC: for (int i = 0; i < N_IN; i++) {
#pragma HLS PIPELINE II=1
            acc += ((int32_t)in[i] - IN1_ZP)
                 * W1[j * N_IN + i];
        }
        hid[j] = clamp(
            requant(acc, M1[j], S1[j]) + OUT1_ZP,
            OUT1_ZP);
    }

    /* 2층: 32 -> 10, 활성화 함수 없음 */
    L2_NEURON: for (int k = 0; k < N_OUT; k++) {
        int32_t acc = B2[k];
        L2_MAC: for (int j = 0; j < N_HID; j++) {
#pragma HLS PIPELINE II=1
            acc += ((int32_t)hid[j] - IN2_ZP)
                 * W2[k * N_HID + j];
        }
        out[k] = clamp(
            requant(acc, M2[k], S2[k]) + OUT2_ZP,
            -128);
    }
}

int mnist_argmax(const int8_t v[N_OUT])
{
    int best = 0;
    ARGMAX: for (int k = 1; k < N_OUT; k++)
        if (v[k] > v[best]) best = k;
    return best;
}
```

## 8. FPGA 구현 관점

| 항목       |   수량 |
|------------|-------:|
| 1층 MAC    | 25,088 |
| 2층 MAC    |    320 |
| 총 MAC     | 25,408 |
| 1층 가중치 | 25,088 |
| 2층 가중치 |    320 |

`#pragma HLS PIPELINE II=1`은 1클럭마다 새로운 루프 반복을 시작하도록
요청합니다. 누산기 의존성과 메모리 포트 제한에 따라 실제 II는 달라질 수
있습니다.

### 검증 시 주의사항

1.  `OUT1_ZP`와 `IN2_ZP`는 동일한 은닉층 양자화 규격과 일치해야 합니다.
2.  `B1`, `B2`는 각 MAC 누산기 스케일에 맞게 양자화되어야 합니다.
3.  가중치 인덱스는 뉴런 우선 행렬 배치입니다.
4.  음수 시프트 및 범위를 벗어난 시프트가 발생하지 않도록 모델
    파라미터를 검증해야 합니다.
5.  INT32 누산 및 zero point 덧셈의 오버플로 가능성을 검토해야 합니다.
6.  가중치, 헤더 파일, 입력 전처리, 참조 모델 출력이 있어야 C
    시뮬레이션과 RTL 검증을 수행할 수 있습니다.
7.  본 문서는 제공된 코드를 분석한 것으로 실제 HLS 합성이나 Basys3 실행
    검증은 수행하지 않았습니다.
