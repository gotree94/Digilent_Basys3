# Vitis HLS `mnist_mlp` 테스트벤치(Testbench) 작성 가이드

Vitis HLS의 테스트벤치(`mnist_mlp_tb.cpp`)는 **합성되지 않는(Non-synthesizable) 일반 C++ 코드**로, 하드웨어 커널(`mnist_mlp`)이 소프트웨어 기준 모델(Golden Reference)과 정확히 같은 결과를 내는지 검증하는 역할을 합니다.

## 1. HLS 테스트벤치의 핵심 원칙

1. **합성 제약 없음:** `main()` 함수 안에서 `printf`, `fopen`, `std::vector`, `malloc`, `float`/`double` 등을 자유롭게 사용할 수 있습니다.
2. **Self-Checking (자가 검증) 및 반환값 규칙:**
   * 테스트 통과 시 `return 0;`, 실패 시 `return 1;` (0이 아닌 값)을 반환해야 합니다.
   * Vitis HLS의 **C/RTL Cosimulation**은 `main()`의 반환값이 `0`일 때만 검증 통과(`PASS`)로 판정합니다.
3. **Golden Reference 비교:**
   * HLS 커널과 동일한 수학적 동작을 하는 순수 C/C++ 참조 함수(또는 Python에서 미리 계산해 저장한 정답 파일)와 출력을 비교합니다.
4. **C/RTL Cosim 고려:**
   * 너무 많은 테스트 벡터를 넣으면 RTL 시뮬레이션 시간이 매우 길어집니다. C-Sim에서는 수백\~수천 개를 돌리더라도, Cosim 단계에서는 대표 샘플 **1\~10개**로 빠르게 검증하는 것이 일반적입니다.

## 2. `mnist_mlp` 테스트벤치 전체 예제 코드 (`mnist_mlp_tb.cpp`)

아래 코드는 `mnist_mlp`의 출력인 `pred`(예측 숫자)와 `scores[10]`(클래스별 점수)을 Golden Reference와 비교하여 검증하는 구조입니다.

```cpp
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <cmath>
#include "mnist_mlp.h"
#include "weights_int8.h"
#include "weights_scale.h"

// ---------------------------------------------------------
// 1. Golden Reference (소프트웨어 기준 모델)
//    HLS Pragma가 없는 순수 C++로 동일한 정수 연산을 수행합니다.
// ---------------------------------------------------------
static void mnist_mlp_ref(
    const pixel_t image[MNIST_IN_DIM],
    int32_t *pred_ref,
    int32_t scores_ref[MNIST_OUT_DIM]
) {
    int8_t a1_q[MNIST_H1];

    // Layer 1: 784 -> 32
    for (int n = 0; n < MNIST_H1; n++) {
        int64_t acc = (int64_t)B1_Q[n];
        for (int i = 0; i < MNIST_IN_DIM; i++) {
            acc += (int64_t)image[i] * (int64_t)W1_Q[i * MNIST_H1 + n];
        }

        // ReLU + Q24 재양자화
        if (acc <= 0) {
            a1_q[n] = 0;
        } else {
            int64_t scaled = (acc * (int64_t)A1_INV_Q24 + (1LL << 23)) >> 24;
            if (scaled > 127) scaled = 127;
            if (scaled < 0)   scaled = 0;
            a1_q[n] = (int8_t)scaled;
        }
    }

    // Layer 2: 32 -> 10
    int32_t best_score = -2147483648;
    int32_t best_idx = 0;

    for (int m = 0; m < MNIST_OUT_DIM; m++) {
        int64_t acc2 = (int64_t)B2_Q[m];
        for (int n = 0; n < MNIST_H1; n++) {
            acc2 += (int64_t)a1_q[n] * (int64_t)W2_Q[n * MNIST_OUT_DIM + m];
        }
        scores_ref[m] = (int32_t)acc2;
        if ((int32_t)acc2 > best_score) {
            best_score = (int32_t)acc2;
            best_idx = m;
        }
    }
    *pred_ref = best_idx;
}

// ---------------------------------------------------------
// 2. 메인 테스트벤치 함수
// ---------------------------------------------------------
int main() {
    const int NUM_TESTS = 5; // Cosim 속도를 고려해 5개 샘플만 테스트 (C-Sim 시 확대 가능)
    int errors = 0;

    pixel_t image[MNIST_IN_DIM];
    int32_t pred_dut = -1, pred_ref = -1;
    int32_t scores_dut[MNIST_OUT_DIM];
    int32_t scores_ref[MNIST_OUT_DIM];

    // 재현 가능한 테스트를 위한 난수 시드 고정
    std::srand(42);

    for (int t = 0; t < NUM_TESTS; t++) {
        // [옵션 A] 랜덤 더미 이미지 생성 (0 ~ 255)
        for (int i = 0; i < MNIST_IN_DIM; i++) {
            image[i] = (pixel_t)(std::rand() % 256);
        }

        // [옵션 B] 실제 MNIST 이미지 파일(.bin 등)에서 읽어오고 싶다면 여기서 fread() 사용

        // HLS 커널(DUT: Design Under Test) 실행
        mnist_mlp(image, &pred_dut, scores_dut);

        // 소프트웨어 기준 모델(Golden Reference) 실행
        mnist_mlp_ref(image, &pred_ref, scores_ref);

        // 결과 비교 (예측값 pred 검증)
        bool sample_ok = true;
        if (pred_dut != pred_ref) {
            std::printf("[FAIL] Test %d: pred mismatch (DUT=%d, REF=%d)\n",
                        t, pred_dut, pred_ref);
            sample_ok = false;
        }

        // 결과 비교 (10개 클래스 점수 scores 검증)
        for (int m = 0; m < MNIST_OUT_DIM; m++) {
            if (scores_dut[m] != scores_ref[m]) {
                std::printf("[FAIL] Test %d: scores[%d] mismatch (DUT=%d, REF=%d)\n",
                            t, m, scores_dut[m], scores_ref[m]);
                sample_ok = false;
            }
        }

        if (sample_ok) {
            std::printf("[PASS] Test %d: pred=%d\n", t, pred_dut);
        } else {
            errors++;
        }
    }

    // 최종 결과 출력 및 반환값 처리
    if (errors == 0) {
        std::printf("\n=== TEST PASSED (%d/%d) ===\n", NUM_TESTS, NUM_TESTS);
        return 0; // 필수: 성공 시 0 반환
    } else {
        std::printf("\n=== TEST FAILED (errors=%d) ===\n", errors);
        return 1; // 필수: 실패 시 0이 아닌 값 반환
    }
}
```

## 3. 실제 MNIST 데이터셋과 연동하는 팁

현재 예제 코드는 빠르게 동작을 확인하기 위해 `std::rand()`로 더미 이미지를 만들었지만, 실제 손글씨 숫자 정확도까지 검증하고 싶다면 **Python에서 테스트 데이터와 정답을 추출해 파일로 읽는 방식**을 추천합니다.

1. **Python (`export_test_vectors.py`):**
   * `image.bin` (크기: `784` 바이트, `uint8`) 또는 `test_images.h` (C 헤더 배열) 형태로 저장합니다.
   * Python의 양자화 추론 결과(`label`, `expected_scores`)도 함께 저장합니다.
2. **테스트벤치 (`mnist_mlp_tb.cpp`):**
   * `fopen("image.bin", "rb")` 및 `fread()`로 이미지를 읽어 `image` 배열에 채웁니다.
   * **주의:** Vitis HLS GUI에서 외부 파일을 읽을 때는 프로젝트 설정에서 **Add Files (Test Bench)**로 데이터 파일(`image.bin` 등)을 함께 등록해야 C-Sim / Cosim 실행 디렉터리에 자동으로 복사됩니다.

## 4. Vitis HLS에서의 검증 흐름 (3단계)

| 단계 | 실행 메뉴 | 확인 사항 |
| :--- | :--- | :--- |
| **1. C Simulation** | `Run C Simulation` | `mnist_mlp_ref`와 `mnist_mlp` 결과가 100% 일치하고 `return 0`으로 끝나는지 확인 |
| **2. C Synthesis** | `Run C Synthesis` | 예상 Latency(클럭 수), Initiation Interval(`II=1` 달성 여부), DSP/BRAM/LUT 사용량 확인 |
| **3. C/RTL Cosimulation** | `Run C/RTL Cosimulation` | 생성된 Verilog/VHDL RTL이 테스트벤치와 연동되어 `PASS`하는지 확인 (실제 클럭 수 측정) |