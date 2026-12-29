# model_weights.h

## 역할
학습된 MNIST 모델의 **int8 가중치/바이어스/양자화 파라미터**를 C 배열로 내장한 헤더다. `mnist_core.c`가 추론 시 이 값을 사용한다.

> 파일 주석 기준: `03_export_weights.py`에서 자동 생성된 파일(수동 편집 대상 아님).

## 코드 구조(요약)

### 포함/가드
- `#ifndef MODEL_WEIGHTS_H / #define MODEL_WEIGHTS_H`
- `#include <stdint.h>`

### 양자화 zero-point 상수
- `#define IN1_ZP   (-128)` : 1층 입력 zero-point
- `#define OUT1_ZP  (-128)` : 1층 출력(은닉 activation) zero-point
- `#define IN2_ZP   (-128)` : 2층 입력 zero-point (은닉값 도메인)
- `#define OUT2_ZP  (24)`   : 2층 출력 zero-point (최종 점수 도메인)

## 배열/파라미터 상세

### 1층 (784 -> 32)
- `static const int8_t  W1[25088]`
  - 크기 = `32 * 784 = 25088`
  - 배치: `W1[j * N_IN + i]` (뉴런 j, 입력 i)
- `static const int32_t B1[32]`
  - 각 은닉 뉴런 바이어스
- `static const int32_t M1[32]`
  - 재양자화 multiplier (per-neuron)
- `static const int8_t  S1[32]`
  - 재양자화 shift 파라미터 (per-neuron)

### 2층 (32 -> 10)
- `static const int8_t  W2[320]`
  - 크기 = `10 * 32 = 320`
  - 배치: `W2[k * N_HID + j]`
- `static const int32_t B2[10]`
  - 출력 클래스별 바이어스
- `static const int32_t M2[10]`
  - 재양자화 multiplier
- `static const int8_t  S2[10]`
  - 재양자화 shift 파라미터

## `mnist_core.c`와의 대응 관계
- 1층 MAC: `(in[i] - IN1_ZP) * W1[...] + B1[j]`
- 1층 재양자화: `requant(acc, M1[j], S1[j]) + OUT1_ZP` 후 `OUT1_ZP` 하한 clamp(ReLU 효과)
- 2층 MAC: `(hid[j] - IN2_ZP) * W2[...] + B2[k]`
- 2층 재양자화: `requant(acc, M2[k], S2[k]) + OUT2_ZP` 후 `-128..127` clamp

## 파일 특성
- 매우 큰 정적 상수 헤더(약 115KB, 1622라인).
- 코드에 직접 포함되는 방식이라 별도 파일 로딩이 필요 없다(임베디드/HLS에 유리).
- 값은 학습/양자화 결과물이므로, 모델을 바꾸면 이 파일과 `test_vectors.h`를 함께 재생성해야 일관성이 맞는다.
