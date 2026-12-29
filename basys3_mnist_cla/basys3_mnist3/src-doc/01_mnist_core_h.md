# mnist_core.h

## 역할
MNIST int8 추론 코어의 **공용 인터페이스 헤더**다. PC, HLS, MicroBlaze 코드가 모두 이 헤더를 통해 동일한 코어를 호출한다.

## 코드 내용
```c
/* PC, MicroBlaze, HLS 가 ... int8 추론 코어 */
#ifndef MNIST_CORE_H
#define MNIST_CORE_H
#include <stdint.h>

#define N_IN  784
#define N_HID 32
#define N_OUT 10

void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT]);
int  mnist_argmax(const int8_t v[N_OUT]);

#endif
```

## 상세 설명

### 포함 가드
- `#ifndef MNIST_CORE_H / #define MNIST_CORE_H / #endif`로 중복 포함을 방지한다.

### 의존성
- `stdint.h`: `int8_t` 고정폭 정수형 사용.

### 모델 차원 상수
- `N_IN = 784`: 28x28 MNIST 입력 1개(평탄화) 크기.
- `N_HID = 32`: 1층 은닉 뉴런 수.
- `N_OUT = 10`: 숫자 클래스(0~9) 개수.

이 상수는 `mnist_core.c`, `mnist_ip.c/h`, `main_pc.c`, `main_mb.c`, 테스트 코드에서 공통으로 사용된다.

### API

#### `void mnist_infer(const int8_t in[N_IN], int8_t out[N_OUT]);`
- 입력: `in[N_IN]` (int8 양자화 입력 이미지)
- 출력: `out[N_OUT]` (각 클래스 점수, int8)
- 동작: 2층 MLP 추론 수행 (구현은 `mnist_core.c`).

#### `int mnist_argmax(const int8_t v[N_OUT]);`
- 입력: 길이 10 점수 배열
- 출력: 최대값의 인덱스(예측 클래스)
- 동작: 점수 배열에서 가장 큰 값을 가진 클래스를 선택.

## 사용처
- 구현: `mnist_core.c`
- HLS top: `mnist_ip.c`가 `mnist_infer`/`mnist_argmax` 호출
- PC: `main_pc.c`가 `mnist_infer` 호출
- 보드: `main_mb.c`가 `mnist_infer`/`mnist_argmax` 호출
