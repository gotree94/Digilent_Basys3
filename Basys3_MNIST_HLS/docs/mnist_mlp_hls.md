# Xilinx(AMD) Vitis HLS `mnist_mlp` 코드 분석

이 코드는 **MNIST 손글씨 숫자 분류용 2층 MLP(다층 퍼셉트론)**를 **정수(INT8/INT32) 연산만으로 FPGA에서 추론**하도록 작성한 Xilinx(AMD) Vitis HLS 커널입니다. 부동소수점(float) 없이 고정소수점 재양자화(requantization)를 사용해 하드웨어 면적과 지연을 줄인 구조입니다.

---

## 한눈에 보는 전체 구조

* **네트워크 형태:** `784 (입력) → 32 (은닉층, ReLU + INT8 재양자화) → 10 (출력 점수, argmax)`
* **호스트 연동 방식:** 제어·결과(`return`, `pred`, `scores`)는 AXI4-Lite(`s_axilite`), 입력 이미지(`image`)는 BRAM 인터페이스로 연결됩니다.
* **핵심 설계 포인트:** 1층은 **시간 축 파이프라이닝(BRAM 절약)**, 2층은 **완전 언롤(병렬 MAC)**로 비대칭 최적화를 했습니다.

---

## 핵심 구간별 상세 설명

### 1. `requant_relu_to_int8`: ReLU + Q24 고정소수점 재양자화
1층 누적값 `acc`는 `int32` 범위의 큰 정수일 수 있으므로, 다음 층(`W2_Q`가 `int8`)에 넣기 위해 `0..127` 범위의 `int8`로 줄입니다.

* `if (x <= 0) return 0;` → **ReLU** 적용.
* `((int64_t)x * (int64_t)A1_INV_Q24 + (1LL << 23)) >> 24`
  * `A1_INV_Q24`는 $\text{round}(2^{24} / \text{A1\_SCALE})$입니다.
  * 곱셈 후 `1LL << 23`($0.5 \times 2^{24}$)을 더해 **반올림(round)** 효과를 낸 뒤 24비트 산술 시프트합니다.
  * 중간 곱셈을 `int64_t`로 승격해 오버플로를 방지합니다.
* `127` 초과 시 포화(clamp), 최종 `int8_t` 반환.

### 2. 인터페이스 및 메모리 Pragmas
```cpp
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=pred   bundle=CTRL
#pragma HLS INTERFACE s_axilite port=scores bundle=CTRL
#pragma HLS INTERFACE bram      port=image
#pragma HLS BIND_STORAGE variable=image type=ram_1p impl=bram
```
* `CTRL` 번들로 묶인 `s_axilite`는 Zynq/MPSoC의 PS(ARM)에서 커널 시작, `pred`, `scores` 레지스터를 읽을 수 있게 합니다.
* `image`는 단일 포트 BRAM(`ram_1p`)으로 바인딩되어 한 클럭에 한 픽셀씩 읽는 전제를 둡니다.

### 3. Layer 1 (`784 -> 32`): 파이프라인 중심 설계
```cpp
static int8_t a1_q[MNIST_H1];
#pragma HLS ARRAY_PARTITION variable=a1_q complete dim=1
```
* `a1_q`를 완전 분할(`complete`)해 2층에서 32개 은닉 값을 동시에 읽을 수 있게 합니다.
* `L1_NEURON`에는 `PIPELINE OFF`, 안쪽 `L1_MAC`에는 `PIPELINE II=1`이 걸려 있습니다.
  * **의미:** 32개 뉴런을 한꺼번에 병렬화하지 않고, 뉴런 하나씩 784번의 MAC을 II=1로 흘려보냅니다.
  * **장점:** DSP와 BRAM 포트 경쟁을 줄여 리소스 사용량을 낮춥니다.
  * **단점:** 1층 전체 지연이 대략 `32 × 784` 클럭 수준으로 늘어납니다.

### 4. Layer 2 (`32 -> 10`): 완전 언롤 + Argmax
```cpp
L2_NEURON: for (int m = 0; m < MNIST_OUT_DIM; m++) {
#pragma HLS UNROLL
    ...
    L2_MAC: for (int n = 0; n < MNIST_H1; n++) {
    #pragma HLS UNROLL
```
* `32 × 10 = 320`개의 곱셈-누적(MAC)이 모두 펼쳐져 병렬/트리 형태로 합성될 수 있습니다.
* `a1_q`가 완전 분할되어 있으므로 포트 병목 없이 2층을 빠르게 계산합니다.
* 각 클래스 `m`의 점수를 `scores[m]`에 저장하면서 동시에 최댓값(`best_score`, `best_idx`)을 갱신해 `*pred`에 기록합니다.

---

## 합성·실행 시 눈여겨볼 주의점

| 항목 | 확인 포인트 |
| :--- | :--- |
| **`static int8_t a1_q`** | 재진입(reentrant)이나 다중 인스턴스에는 불리할 수 있으나, 단일 커널에서는 상태 유지가 명확합니다. |
| **1층 `W1_Q` 접근** | `W1_Q[i * MNIST_H1 + n]`가 `weights_int8.h`에서 ROM(`ap_memory` / BRAM)으로 추론되는지, `PIPELINE II=1`에서 타이밍/포트 충돌이 없는지 코시뮬레이션(C/RTL Cosim)으로 확인해야 합니다. |
| **2층 `UNROLL` 비용** | `32 × 10` 언롤은 빠르지만 DSP/LUT 사용량이 튈 수 있습니다. 타깃 FPGA 여유가 부족하면 `L2_MAC`만 부분 언롤하거나 파이프라인으로 타협하는 편이 안전합니다. |
| **부호/오버플로** | `acc_t`가 최소 `int32` 이상인지(특히 1층 `uint8 * int8` 누적 최대치 기준), `best_score` 초기값 `-2147483648`이 `acc2` 타입과 맞는지 점검하세요. |