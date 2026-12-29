# tb_mnist_ip.c

## 역할
HLS용 C 테스트벤치다. `mnist_ip()`의 출력이 기대값(`test_vectors.h`)과 일치하는지 검증하고, `PASS/FAIL`을 반환한다.

## 코드 내용 핵심
```c
/* HLS 테스트벤치. TFLite 기준 출력과 비교. 반환 0이면 PASS */
#include <stdio.h>
#include "mnist_ip.h"
#include "test_vectors.h"

int main(void)
{
    int errors = 0, correct = 0;
    for (int n = 0; n < N_VEC; n++) {
        int8_t scores[N_OUT];
        int pred = mnist_ip(&TV_IN[n * N_IN], scores);
        for (int k = 0; k < N_OUT; k++)
            if (scores[k] != TV_OUT[n * N_OUT + k]) errors++;
        if (pred == TV_LABEL[n]) correct++;
        printf("vec %2d: pred=%d label=%d\n", n, pred, TV_LABEL[n]);
    }
    printf("correct %d/%d, mismatch %d -> %s\n",
           correct, N_VEC, errors, errors ? "FAIL" : "PASS");
    return errors ? 1 : 0;
}
```

## 상세 설명

### 검증 대상
- DUT(Device Under Test): `mnist_ip()`
- 참조 데이터: `test_vectors.h`
  - `TV_IN`: 입력 이미지들
  - `TV_OUT`: 기대 점수(클래스 10개)
  - `TV_LABEL`: 정답 라벨

### 루프 동작 (벡터당)
1. `scores[N_OUT]` 버퍼 준비
2. `mnist_ip(&TV_IN[n * N_IN], scores)` 호출
   - 입력은 n번째 784바이트 블록 시작 주소
3. 점수 비교
   - `scores[k]`와 `TV_OUT[n*N_OUT + k]`가 다르면 `errors++`
4. 예측 비교
   - `pred == TV_LABEL[n]`이면 `correct++`
5. 벡터별 결과 출력 (`pred`, `label`)

### 종료 조건
- 최종 요약 출력: `correct N_VEC개, mismatch 개수, PASS/FAIL`
- 반환값:
  - `0`: 모든 점수 일치 (`PASS`)
  - `1`: 하나라도 불일치 (`FAIL`)

## 의미/활용
- Vitis HLS C simulation / C-RTL co-simulation에서 기능 일치 여부를 빠르게 확인하는 용도.
- `mnist_core` 또는 `mnist_ip` 변경 후 회귀 확인 기준으로 사용 가능.
- 점수 배열까지 완전 일치(정답만 맞는지보다 엄격한 기준)를 확인한다는 점이 중요하다.
