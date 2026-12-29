# mnist_ip.c

## 역할
Vitis HLS용 **최상위(top) 함수 구현**이다. 공통 추론 코어(`mnist_core`)를 호출하고, HLS 인터페이스 지시문을 통해 AXI-Lite 레지스터 인터페이스를 정의한다.

## 코드 내용
```c
/* HLS 최상위 함수. 인터페이스만 정의하고 계산은 mnist_core.c에 둔다. */
#include "mnist_ip.h"

int mnist_ip(const int8_t img[N_IN], int8_t scores[N_OUT])
{
#pragma HLS INTERFACE s_axilite port=img
#pragma HLS INTERFACE s_axilite port=scores
#pragma HLS INTERFACE s_axilite port=return

    int8_t out[N_OUT];
    mnist_infer(img, out);
    COPY: for (int k = 0; k < N_OUT; k++)
        scores[k] = out[k];
    return mnist_argmax(out);
}
```

## 상세 설명

### 1) top 함수 시그니처
- 입력 `img[N_IN]`: 추론할 28x28 int8 이미지
- 출력 `scores[N_OUT]`: 클래스별 점수
- 반환 `int`: 예측 숫자

이 형태는 HLS에서 C 함수 인자/반환값을 AXI 인터페이스로 매핑하기 쉽다.

### 2) HLS 인터페이스 지시문
`#pragma HLS INTERFACE s_axilite port=...`

- `port=img`: 입력 버퍼를 AXI-Lite로 접근 가능하게 설정
- `port=scores`: 출력 점수 버퍼를 AXI-Lite로 접근 가능하게 설정
- `port=return`: 제어/반환 레지스터(ap_start/ap_done/ap_return 등)도 AXI-Lite로 노출

즉, MicroBlaze가 레지스터/메모리 맵 인터페이스를 통해 이미지 전달, 실행, 결과 읽기를 수행할 수 있게 한다.

### 3) 처리 흐름
1. `int8_t out[N_OUT]` 로컬 버퍼 선언
2. `mnist_infer(img, out)`로 추론 수행
3. `scores[k] = out[k]`로 결과 복사 (`COPY` 루프)
4. `mnist_argmax(out)` 반환

`out`을 거쳐 복사하는 이유는 구현을 단순하게 유지하면서, 출력 포트(`scores`)와 내부 계산 버퍼를 분리하기 위함으로 볼 수 있다.

### 4) 설계 포인트
- 계산 로직은 `mnist_core.c`에 두고, 이 파일은 **HLS 인터페이스/엔트리 포인트**만 담당한다.
- 같은 코어를 SW 테스트와 HW 합성에 재사용하기 쉬운 구조다.
- 현재는 AXI-Lite 중심의 단순 인터페이스이므로 구현은 명확하지만, 대량 데이터 전송 성능은 AXI-Stream/DMA 구조보다 제한적일 수 있다(설계 의도에 따라 적절).
