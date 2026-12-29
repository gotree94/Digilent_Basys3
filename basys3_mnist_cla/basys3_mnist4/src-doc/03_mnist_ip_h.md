# mnist_ip.h

## 역할
HLS 합성용 **최상위 IP 함수의 헤더**다. `mnist_core`를 감싸는 top-level 엔트리 포인트를 외부에 선언한다.

## 코드 내용
```c
#ifndef MNIST_IP_H
#define MNIST_IP_H
#include "mnist_core.h"
int mnist_ip(const int8_t img[N_IN], int8_t scores[N_OUT]);
#endif
```

## 상세 설명

### 포함 관계
- `mnist_core.h`를 포함해 `N_IN`, `N_OUT`, `int8_t` 타입 정의를 사용한다.

### 선언된 함수
`int mnist_ip(const int8_t img[N_IN], int8_t scores[N_OUT]);`

- `img`: 입력 이미지(784 bytes, int8)
- `scores`: 출력 점수 배열(10 bytes, int8)
- 반환값: `mnist_argmax`로 계산한 예측 클래스(0~9)

### 의미
- `mnist_core.c`의 순수 추론 로직을 HLS IP의 명확한 top 함수로 노출하는 역할이다.
- 테스트벤치(`tb_mnist_ip.c`)와 HLS 합성 시 이 함수명이 진입점이 된다.
