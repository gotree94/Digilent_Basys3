# 03. Vitis HLS 구현 상세

이 문서는 `hls/src/mnist_mlp.cpp`의 구조와 Vitis HLS 2022.2 설정을 설명합니다.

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
cd C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\hls
vitis_hls -f run_hls.tcl
```

### 8-1. 실행 시 가장 먼저 만나는 함정: `run_hls.tcl`의 UTF-8 BOM

현재 패키지의 `run_hls.tcl`은 UTF-8 **BOM(`EF BB BF`)** 을 포함하고 있습니다. Vitis HLS 2022.2의 Tcl 인터프리터는 BOM을 명령어로 읽어 `hls/vitis_hls.log`에 아래 오류를 남기고 **1.5초 만에 종료**합니다 (C sim/합성 자체는 시작도 안 함).

```text
invalid command name "癤¿#"
    while executing
"癤¿# Vitis HLS 2022.2 Tcl script for MNIST MLP (784-32-10) inference IP"
    (file "run_hls.tcl" line 1)
```

**해결:** `run_hls.tcl`을 **UTF-8 without BOM** 으로 다시 저장합니다.

- 메모장: `파일 > 다른 이름으로 저장` → 인코딩 **UTF-8** (Windows 11의 "UTF-8"은 BOM 없음; "UTF-8 with BOM" 선택 금지)
- VS Code: 우측 하단 인코딩 → **Save with Encoding > UTF-8** (UTF-8 with BOM 아님)
- PowerShell로 확인/제거:
  ```powershell
  $p = '.\run_hls.tcl'
  $b = [System.IO.File]::ReadAllBytes($p)
  if ($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
      [System.IO.File]::WriteAllBytes($p, $b[3..($b.Length-1)])
  }
  ```
- 다시 실행 후 `vitis_hls.log`에서 `csim_design` → `csynth_design` → `export_design` 순으로 진행되는지 확인합니다.

### 8-2. Export 결과 위치 (`./ip_export` vs `export.zip`)

`export_design -format ip_catalog -output ./ip_export`는 **폴더** `hls/ip_export/` 에 IP 카탈로그를 생성합니다. `-output ./ip_export.zip` 처럼 `.zip`으로 끝내거나 HLS GUI의 **Export RTL → Export as Zip** 을 선택하면 zip 패키지가 만들어집니다.

현재 이 프로젝트에 실제로 존재하는 export 산출물은 **`vivado/export.zip`** 입니다. 안에는 Vivado가 IP로 인식하는 데 필요한 다음 항목이 들어 있습니다.

```text
component.xml                              ← IP 정의 (vlnv: xilinx.com:hls:mnist_mlp:1.0)
hdl/verilog/mnist_mlp.v                    ← 합성된 Top RTL
hdl/verilog/mnist_mlp_CTRL_s_axi.v         ← AXI-Lite 제어/결과 레지스터
hdl/verilog/*.dat                          ← W1_Q / B1_Q ROM 초기화 데이터
drivers/mnist_mlp_v1_0/src/xmnist_mlp_hw.h ← 레지스터 주소 매크로
xgui/mnist_mlp_v1_0.tcl                    ← Vivado IP 파라미터 GUI
```

**Vivado IP Repository에는 zip을 직접 등록할 수 없으므로, 이 zip을 먼저 압축 해제한 뒤 그 폴더를 등록합니다.** 자세한 절차는 `docs/04_Vivado_Integration_Guide.md` 6장을 참고하세요.

생성된 `xmnist_mlp_hw.h`의 `s_axi_CTRL` 레지스터 맵(펌웨어 작성 시 사용):

| 오프셋 | 이름 | 설명 |
|---|---|---|
| `0x00` | `XMNIST_MLP_CTRL_ADDR_AP_CTRL` | bit0 `ap_start`, bit1 `ap_done`, bit2 `ap_idle` |
| `0x10` | `XMNIST_MLP_CTRL_ADDR_PRED_R_DATA` | 예측 숫자(0~9) |
| `0x14` | `XMNIST_MLP_CTRL_ADDR_PRED_R_CTRL` | bit0 `pred_r_ap_vld` |
| `0x40~0x7F` | `XMNIST_MLP_CTRL_ADDR_SCORES_BASE` | 10개 클래스 logits (int32 × 10) |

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
