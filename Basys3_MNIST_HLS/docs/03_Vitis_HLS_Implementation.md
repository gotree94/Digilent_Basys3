# 03. Vitis HLS 구현 상세

이 문서는 `hls/src/mnist_mlp.cpp`의 구조와 Vitis HLS 2022.2 설정을説明합니다.

## 1. Top function

```cpp
void mnist_mlp(
    const pixel_t image[MNIST_IN_DIM],
    int32_t *pred,
    int32_t scores[MNIST_OUT_DIM]
);
```

- `image[784]`: 입력 이미지(BRAM 인터페이스)
- `pred`: 예측 클래스(0~9)
- `scores[10]`: 각 클래스 logits (디버그/확률 해석용)

## 2. 인터페이스 프라그마

```cpp
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=pred   bundle=CTRL
#pragma HLS INTERFACE s_axilite port=scores bundle=CTRL
#pragma HLS INTERFACE bram      port=image
```

### s_axilite
- `return`: start/done/idle 등 HLS 제어 신호
- `pred`, `scores`: MicroBlaze가 읽는 결과 레지스터

### bram
- `image`: 784바이트 입력 버퍼
- Vivado에서 AXI BRAM Controller가 접근할 BRAM에 연결

### BIND_STORAGE
```cpp
#pragma HLS BIND_STORAGE variable=image type=ram_1p impl=bram
```
입력 이미지를 BRAM으로 구현하도록 명시합니다.

## 3. 데이터 타입

```cpp
typedef uint8_t pixel_t;  // 0~255
typedef int8_t  w_t;      // 양자화 가중치
typedef int32_t bias_t;   // 양자화 bias
typedef int32_t acc_t;    // 누적기
```

float 연산을 쓰지 않으므로 DSP 자원을 정수 MAC에 효율적으로 사용할 수 있습니다.

## 4. Layer1 (784 → 32)

```cpp
for (int n = 0; n < MNIST_H1; n++) {
    acc_t acc = B1_Q[n];
    for (int i = 0; i < MNIST_IN_DIM; i++) {
        acc += (acc_t)image[i] * (acc_t)W1_Q[i * MNIST_H1 + n];
    }
    a1_q[n] = requant_relu_to_int8(acc);
}
```

특징:
- 은닉 뉴런 단위로 하나의 누적기를 사용
- 784개 MAC을 순차 수행 (시간 분할)
- `a1_q`는 배열 전체 파티셔닝하여 Layer2에서 동시 접근 가능

### 최적화 포인트
- 현재는 자원 여유 중심의 기본 구조
- 속도를 높이려면 `L1_NEURON` 루프에 `PIPELINE` 또는 `UNROLL` 적용 가능
- 완전 언롤은 DSP/LUT 사용량이 급증하므로 Basys3에서는 주의

## 5. ReLU + 재양자화

```cpp
static inline int8_t requant_relu_to_int8(acc_t x) {
    if (x <= 0) return 0;
    acc_t scaled = (acc_t)(((int64_t)x * (int64_t)A1_INV_Q24 + (1LL << 23)) >> 24);
    if (scaled > 127) scaled = 127;
    return (int8_t)scaled;
}
```

- 음수는 ReLU로 0
- 양수는 `A1_SCALE`로 나누어 int8 범위로 재양자화
- Q24 고정소수점으로 나눗셈을 곱셈+시프트로 대체

## 6. Layer2 (32 → 10) + argmax

```cpp
for (int m = 0; m < MNIST_OUT_DIM; m++) {
    acc_t acc2 = B2_Q[m];
    for (int n = 0; n < MNIST_H1; n++) {
        acc2 += (acc_t)a1_q[n] * (acc_t)W2_Q[n * MNIST_OUT_DIM + m];
    }
    scores[m] = acc2;
    if (acc2 > best_score) { best_score = acc2; best_idx = m; }
}
*pred = best_idx;
```

Layer2는 크기가 작으므로 완전 언roll을 사용해 10개 출력을 병렬 계산합니다.

## 7. C 시뮬레이션 테스트벤치

`hls/tb/tb_mnist_mlp.cpp`는 `test_samples.h`의 실제 MNIST 샘플 5개를 사용합니다.

```cpp
mnist_mlp(img, &pred, scores);
if (pred != TEST_LABELS[t]) errors++;
```

출력 예:
```text
sample 0 label=7 pred=7 scores=...
  [OK]
TEST PASS
```

일부 재학습 모델에서는 5개 샘플 중 불일치가 날 수 있습니다. 그 경우 `quantize_export.py`를 다시 실행해 테스트 샘플을 갱신해야 합니다.

## 8. run_hls.tcl

```tcl
open_project -reset mnist_mlp_hls
set_top mnist_mlp
add_files src/mnist_mlp.cpp -cflags "-I./src"
add_files -tb tb/tb_mnist_mlp.cpp -cflags "-I./src -I./tb"
open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default
csim_design
csynth_design
export_design -format ip_catalog -output ./ip_export
exit
```

실행:
```bat
vitis_hls -f run_hls.tcl
```

## 9. Synthesis 결과 확인 포인트

- II(Layer1 inner loop)가 1인지 확인
- DSP 사용량이 Basys3(90개) 이내인지 확인
- BRAM 사용량이 과하지 않은지 확인
- `ap_start`, `ap_done`, `ap_idle`이 생성되었는지 확인
- `scores` 배열이 AXI-Lite 레지스터/메모리로 어떻게 매핑되었는지 확인 (`xmnist_mlp_hw.h`)

## 10. 자주 나오는 오류

### 10-1. `weights_int8.h`를 못 찾음
HLS 프로젝트 cflags에 `-I./src`가 들어 있는지 확인하세요.

### 10-2. `A1_INV_Q24` 미정의
`python/gen_hls_scale.py`를 실행해 `weights_scale.h`가 생성되었는지 확인하세요.

### 10-3. C sim은 통과하는데 정확도가 낮음
파이썬 양자화 경로와 HLS 경로의 배열 순서가 다른지 확인하세요.
- W1: `i * 32 + n`
- W2: `n * 10 + m`

### 10-4. BRAM 포트가 Vivado에서 안 보임
HLS 인터페이스가 `bram`으로 합성되었는지 Synthesis 리포트에서 확인하고, `BIND_STORAGE` 프라그마를 확인하세요.
