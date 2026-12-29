# mnist_core.c

## 역할
MNIST 분류를 수행하는 **공통 int8 추론 코어 구현**이다. 학습된 가중치(`model_weights.h`)를 사용해 2층 완전연결망을 계산한다. HLS/PC/MicroBlaze가 동일 로직을 공유한다.

## 코드 구성

### 포함 파일
```c
#include "mnist_core.h"
#include "model_weights.h"
```
- `mnist_core.h`: API/차원 상수
- `model_weights.h`: W/B/M/S 및 zero-point 상수

### 내부 헬퍼 함수

#### `static int32_t requant(int32_t acc, int32_t mult, int shift)`
양자화 누적값(`acc`)을 다음 층/출력 스케일의 int8 도메인으로 재양자화한다.

- `total = 31 - shift`
- `round = 1 << (total - 1)` (반올림용)
- 반환: `((int64_t)acc * mult + round) >> total`

핵심 포인트:
- `int64_t`로 곱을 계산해 오버플로를 방지한다.
- 라운딩 후 오른쪽 시프트로 스케일을 맞춘다.

#### `static int8_t clamp(int32_t v, int32_t lo)`
- `v < lo`면 `lo`, `v > 127`이면 `127`, 그 외 `v`를 반환.
- 하한(`lo`)을 인자로 받아 층별로 다른 하한을 적용한다(1층은 ReLU를 위해 `OUT1_ZP`).

## `mnist_infer` 상세

```c
void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT])
```

### 1) 1층: 784 -> 32 (ReLU)
```c
L1_NEURON: for (int j = 0; j < N_HID; j++) {
    int32_t acc = B1[j];
    L1_MAC: for (int i = 0; i < N_IN; i++) {
#pragma HLS PIPELINE II=1
        acc += ((int32_t)in[i] - IN1_ZP) * W1[j * N_IN + i];
    }
    hid[j] = clamp(requant(acc, M1[j], S1[j]) + OUT1_ZP, OUT1_ZP);
}
```

- 바이어스 초기화: `acc = B1[j]`
- MAC: 입력 zero-point 보정(`in[i] - IN1_ZP`) 후 가중치 곱 누적
- 가중치 배치: `W1[j * N_IN + i]` (뉴런 j의 i번째 입력 가중치)
- 재양자화 + 출력 zero-point 반영: `requant(...) + OUT1_ZP`
- ReLU: 하한을 `OUT1_ZP`로 clamp하여 음수 영역(양자화된 0 이하)을 절단

### 2) 2층: 32 -> 10 (로짓 점수)
```c
L2_NEURON: for (int k = 0; k < N_OUT; k++) {
    int32_t acc = B2[k];
    L2_MAC: for (int j = 0; j < N_HID; j++) {
#pragma HLS PIPELINE II=1
        acc += ((int32_t)hid[j] - IN2_ZP) * W2[k * N_HID + j];
    }
    out[k] = clamp(requant(acc, M2[k], S2[k]) + OUT2_ZP, -128);
}
```

- 은닉층 zero-point(`IN2_ZP`) 보정 후 누적
- 재양자화 + `OUT2_ZP` 반영
- 하한 `-128`로 clamp (int8 전체 범위 허용, 활성함수 없음)

### 3) HLS 관련 지시문
- `#pragma HLS PIPELINE II=1`가 MAC 루프(`L1_MAC`, `L2_MAC`)에 적용됨.
- Vitis HLS에서는 해당 루프의 파이프라이닝을 유도한다.
- 일반 C 컴파일러에서는 무시된다.

## `mnist_argmax` 상세
```c
int mnist_argmax(const int8_t v[N_OUT])
{
    int best = 0;
    ARGMAX: for (int k = 1; k < N_OUT; k++)
        if (v[k] > v[best]) best = k;
    return best;
}
```
- 첫 원소를 초기 최대값으로 두고 선형 탐색.
- 동점일 경우 먼저 나온 인덱스를 유지(`>` 비교).

## 설계 의도/특성
- **플랫폼 공통성**: 동일 C 코드로 PC/HLS/임베디드에서 같은 추론 결과를 목표로 함.
- **정수 전용 추론**: 부동소수점 없이 int8/int32/int64만 사용.
- **작은 MLP에 적합한 단순 구조**: 루프 기반으로 HLS 변환과 임베디드 이식이 쉽다.
