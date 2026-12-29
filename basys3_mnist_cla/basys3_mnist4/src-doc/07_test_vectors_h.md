# test_vectors.h

## 역할
`tb_mnist_ip.c`가 사용하는 **테스트 입력/기대 출력/정답 라벨** 데이터 헤더다. HLS/소프트웨어 추론 결과가 기준 구현과 동일한지 확인하는 기준값을 제공한다.

> 파일 주석 기준: 자동 생성된 파일.

## 코드 구조

### 포함/상수
```c
#ifndef TEST_VECTORS_H
#define TEST_VECTORS_H
#include <stdint.h>
#define N_VEC 20
```
- 테스트 벡터 개수는 20개.

### 데이터 배열

#### `static const int8_t TV_IN[15680]`
- 크기 = `N_VEC * N_IN = 20 * 784 = 15680`
- 각 벡터의 28x28 int8 입력 이미지가 연속 저장됨.
- 접근 방식: `&TV_IN[n * N_IN]`

#### `static const int8_t TV_OUT[200]`
- 크기 = `N_VEC * N_OUT = 20 * 10 = 200`
- 각 벡터에 대한 기대 출력 점수 10개가 연속 저장됨.
- 접근 방식: `TV_OUT[n * N_OUT + k]`

#### `static const uint8_t TV_LABEL[20]`
- 각 벡터의 정답 클래스 라벨(0~9).

## 테스트벤치에서의 사용
`tb_mnist_ip.c`는 각 벡터에 대해:
- `mnist_ip()` 출력 점수와 `TV_OUT`를 원소 단위로 비교
- 예측값(argmax)과 `TV_LABEL`를 비교
- 점수 불일치가 하나라도 있으면 `FAIL`

## 파일 특성
- 데이터량이 큰 정적 헤더(약 97KB, 1007라인).
- 테스트의 재현성을 위해 코드 저장소에 고정된 기준값으로 포함된 형태다.
- 모델/양자화/전처리가 바뀌면 기대 출력도 달라지므로 `model_weights.h`와 함께 재생성되어야 한다.
