# 02. Python 학습 및 INT8 양자화

이 문서는 `python/` 폴더의 스크립트가 무엇을 하는지, 그리고 생성된 파일이 HLS로 어떻게 이어지는지 설명합니다.

## 1. 스크립트 구성

| 파일 | 성격 | 입력 | 출력(생성물) |
|---|---|---|---|
| `train_mlp.py` | **[소스]** 직접 실행 | `python/data/*.gz` | `model_float.npz`, `data/x_test_100.npy`, `data/y_test_100.npy` |
| `quantize_export.py` | **[소스]** 직접 실행 | `model_float.npz`, `x_test_100.npy` | `hls/src/weights_int8.h`, `hls/tb/test_samples.h`, `quant_meta.json` |
| `gen_hls_scale.py` | **[소스]** 직접 실행 | `quant_meta.json` | `hls/src/weights_scale.h` (`A1_INV_Q24`) |
| `data/*.gz`, `*.npy` | **[생성]** 스크립트 산출물 | — | 학습/검증 데이터 |

### 1-1. "미리 만들어진 파일"이란 정확히 무엇인가요?

패키지에 동봉된 `model_float.npz`, `quant_meta.json`, `hls/src/weights_int8.h`, `hls/src/weights_scale.h`, `hls/tb/test_samples.h`는 **배포자가 위 3개 스크립트를 미리 돌려서 생성해 둔 결과물**입니다. 즉 "건드리면 안 되는 원본"이 아니라 **재생성 가능한 파이프라인 산출물**입니다.

```text
[소스] train_mlp.py  ──▶  model_float.npz  (새로 생성함)
                                │
[소스] quantize_export.py ──────┴──▶ weights_int8.h / test_samples.h / quant_meta.json
                                          │
[소스] gen_hls_scale.py ──────────────────┴──▶ weights_scale.h (A1_INV_Q24)
                                                    │
                                    [고정 소스] mnist_mlp.h/.cpp 가 #include
                                                    │
                                       vitis_hls → export_design → vivado/export.zip
```

| 파일 | 소유자 | 재학습 시 어떻게 하나요? |
|---|---|---|
| `python/train_mlp.py`, `quantize_export.py`, `gen_hls_scale.py` | 고정 소스 | 그대로 둠 (필요 시 epochs 등만 수정) |
| `hls/src/mnist_mlp.h`, `mnist_mlp.cpp`, `hls/tb/tb_mnist_mlp.cpp` | **고정 소스** | **수정하지 않음.** `#include "weights_int8.h"` 로 생성 헤더를 읽어 들임 |
| `model_float.npz`, `quant_meta.json`, `weights_int8.h`, `weights_scale.h`, `test_samples.h` | **생성 산출물** | 위 3단계를 **순서대로 다시 실행**하면 전부 갱신됨 |

**지금 상태 점검:** `model_float.npz`를 새로 생성하셨다면, 이어서 `quantize_export.py` → `gen_hls_scale.py`까지 실행됐는지 **타임스탬프**로 확인하세요.

```bat
dir python\model_float.npz python\quant_meta.json hls\src\weights_int8.h hls\src\weights_scale.h
```

`model_float.npz`만 새 시간이고 `weights_int8.h`가 예전 시간이라면, HLS는 **새 모델이 아니라 예전 가중치**를 합성하게 됩니다. 이때는 ②③만 다시 돌리면 됩니다(①을 다시 돌릴 필요는 없습니다). 현재 패키지는 09:45:28 → 09:45:47 → 09:45:54 순으로 모두 새 모델 기준으로 맞춰져 있습니다.

## 2. train_mlp.py 상세

### 2-1. 데이터 로드
MNIST 원본 gz 파일을 다운로드합니다.

- `train-images-idx3-ubyte.gz`
- `train-labels-idx1-ubyte.gz`
- `t10k-images-idx3-ubyte.gz`
- `t10k-labels-idx1-ubyte.gz`

idx 형식은 헤더(magic, count, rows, cols)를 `>IIII`로 읽고, 나머지를 uint8 flatten으로 읽습니다.

```python
with gzip.open(path,'rb') as f:
    magic,n,r,c = struct.unpack('>IIII', f.read(16))
    data = np.frombuffer(f.read(), dtype=np.uint8).reshape(n, r*c)
```

픽셀 값은 0~255를 0~1로 나누어 학습에 사용합니다.

### 2-2. 모델 구조
```text
Input(784) → Linear(784,32) → ReLU → Linear(32,10) → Softmax(학습 시에만)
```

학습에는 softmax cross-entropy를 사용하지만, FPGA 추론에서는 마지막 logits의 argmax만 사용합니다. 즉 softmax는 결과 해석에는 필요하지만 예측 클래스 선택에는 필수가 아닙니다.

### 2-3. 학습 설정
- Optimizer: SGD
- lr: 0.1
- batch: 256
- epochs: 5
- seed: 1

현재 생성된 모델의 test accuracy는 약 92.7%입니다. 더高的 정확도를 원하면 epochs를 늘리거나 학습률 스케줄을 추가하면 됩니다.

### 2-4. 저장물
```text
python/model_float.npz   (W1,b1,W2,b2)
python/data/x_test_100.npy
python/data/y_test_100.npy
```

## 3. quantize_export.py 상세

### 3-1. 입력 스케일
MNIST 픽셀은 이미 0~255 정수입니다. HLS는 이를 그대로 `uint8`로 받습니다.

```python
INPUT_SCALE = 255.0
x_q = round(x_float * 255)
```

### 3-2. 가중치 INT8 양자화
단순 대칭 per-tensor 양자화를 사용합니다.

```python
scale = max(abs(W)) / 127
W_q = clip(round(W / scale), -128, 127)
```

- `W1` → `W1_Q` (int8)
- `W2` → `W2_Q` (int8)

### 3-3. bias 정수화
Layer1 입력은 uint8(0~255), 가중치는 `W1_SCALE` 단위이므로 bias는 다음과 같이 정수화합니다.

```python
b1q = round(b1_float * 255.0 / sW1)
```

Layer2 입력은 Layer1 활성화의 양자화 스케일 `A1_SCALE` 단위이므로 다음과 같습니다.

```python
b2q = round(b2_float / (sA1 * sW2))
```

### 3-4. Layer1 활성화 스케일 결정
학습된 모델에 테스트 샘플 100개를 통과시켜 ReLU 출력의 최대값을 구하고, 이를 int8 범위(127)에 맞춥니다.

```python
A1_SCALE = max(relu_output) / 127
```

이 값이 `quant_meta.json`과 HLS 헤더에 기록됩니다.

### 3-5. 정수 추론 시뮬레이션
HLS와 동일한 경로를 파이썬에서 먼저 검증합니다.

```python
z1 = Xq @ W1q + b1q
a1 = relu(z1)
a1q = clip(round(a1 / sA1), 0, 127)
z2 = a1q @ W2q + b2q
pred = argmax(z2)
```

현재 100개 샘플에서 약 96% 정확도가 나옵니다.

## 4. 생성되는 HLS 헤더

### 4-1. weights_int8.h
```c
static const int8_t W1_Q[25088] = { ... };
static const int32_t B1_Q[32]   = { ... };
static const int8_t W2_Q[320]   = { ... };
static const int32_t B2_Q[10]   = { ... };
```

배열 순서:
- `W1_Q[i * 32 + n]`: 입력 i에서 은닉 뉴런 n으로의 가중치
- `W2_Q[n * 10 + m]`: 은닉 뉴런 n에서 클래스 m으로의 가중치

HLS 코드가 이 순서대로 접근하므로 재생성 시 반드시 동일해야 합니다.

### 4-2. test_samples.h
```c
static const uint8_t TEST_IMAGES[5 * 784] = { ... };
static const int32_t TEST_LABELS[5] = { ... };
```

C 시뮬레이션에서 사용할 실제 MNIST 샘플 5개입니다.

### 4-3. quant_meta.json
```json
{
  "quant_accuracy_subset_100": 0.96,
  "sW1": 0.001414...,
  "sW2": 0.0043...,
  "sA1": 5562.03937007874,
  "input_scale": 255.0
}
```

## 5. gen_hls_scale.py

HLS에서 부동소수점 나눗셈을 피하기 위해 Q24 고정소수점 계수를 만듭니다.

```python
A1_INV_Q24 = round(2^24 / A1_SCALE)
```

현재 `quant_meta.json`의 `sA1 = 5562.03937007874` 기준 생성 결과:
```c
#define A1_INV_Q24 3016  /* round(2^24 / A1_SCALE) */
```

HLS 재양자화는 다음과 같이 동작합니다.

```cpp
scaled = (x * A1_INV_Q24 + (1<<23)) >> 24;
```

이는 `x / A1_SCALE`의 정수 근사입니다. Q24를 쓰는 이유는 A1_SCALE이 1보다 훨씬 커서 해상도를 충분히 확보해야 하기 때문입니다.

## 6. 재학습/재양자화 시 주의사항

가중치/스케일은 **C 코드가 아니라 헤더(`#include`)로 컴파일 시점에 박히므로**, 아래 전 체인을 순서대로 다시 거쳐야 보드의 새 모델이 반영됩니다.

1. `train_mlp.py` 실행 → 새 `model_float.npz`, `x_test_100.npy`, `y_test_100.npy`
2. `quantize_export.py` 실행 → 새 `hls/src/weights_int8.h`, `hls/tb/test_samples.h`, `quant_meta.json`
3. `gen_hls_scale.py` 실행 → 새 `hls/src/weights_scale.h`
4. Vitis HLS 프로젝트 reset/rebuild (`open_project -reset` → `csim_design` → `csynth_design`) → `export_design` 로 **새 IP 재export**
5. Vivado: IP Repository **갱신/재등록** (`update_ip_catalog -rebuild`, 기존 BD의 `mnist_mlp` Upgrade 또는 제거 후 재배치) → Generate Bitstream → Export Hardware
6. Vitis: `mb_app` Clean/Build → Program Device → Launch

> 가중치만 바뀌고 HLS IP를 재합성하지 않으면 **이전 모델 RTL이 그대로 비트스트림에 남습니다.** 반대로 `model_float.npz`만 새로 만들고 `quantize_export.py`를 안 돌리면 HLS는 예전 `weights_int8.h`를 읽습니다.

## 7. 정확도를 올리고 싶다면

- epochs 증가 (5 → 10~15)
- 은닉 노드 증가 (32 → 64: 자원/추론 시간 증가)
- 학습률 스케줄링
- INT8 대신 INT16 가중치(정확도 ↑, 자원 ↑)
- per-channel 양자화 구현(난이도 ↑)

Basys3에서는 현재 784-32-10 INT8 조합이 가장 무난한 출발점입니다.


