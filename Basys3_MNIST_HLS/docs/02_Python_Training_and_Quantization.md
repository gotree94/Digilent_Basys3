# 02. Python 학습 및 INT8 양자화

이 문서는 `python/` 폴더의 스크립트가 무엇을 하는지, 그리고 생성된 파일이 HLS로 어떻게 이어지는지 설명합니다.

## 1. 스크립트 구성

| 파일 | 역할 |
|---|---|
| `train_mlp.py` | MNIST 다운로드 → 784-32-10 MLP 학습 → `model_float.npz` 저장 |
| `quantize_export.py` | float 가중치를 INT8로 양자화 → HLS 헤더 생성 |
| `gen_hls_scale.py` | HLS 재양자화에 필요한 Q24 계수 생성 |
| `data/` | MNIST gz 파일, 테스트 샘플 npy 파일 |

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
  "sA1": 5560.0866,
  "input_scale": 255.0
}
```

## 5. gen_hls_scale.py

HLS에서 부동소수점 나눗셈을 피하기 위해 Q24 고정소수점 계수를 만듭니다.

```python
A1_INV_Q24 = round(2^24 / A1_SCALE)
```

생성 결과:
```c
#define A1_INV_Q24 3017
```

HLS 재양자화는 다음과 같이 동작합니다.

```cpp
scaled = (x * A1_INV_Q24 + (1<<23)) >> 24;
```

이는 `x / A1_SCALE`의 정수 근사입니다. Q24를 쓰는 이유는 A1_SCALE이 1보다 훨씬 커서 해상도를 충분히 확보해야 하기 때문입니다.

## 6. 재학습/재양자화 시 주의사항

1. `train_mlp.py` 실행 → 새 `model_float.npz`
2. `quantize_export.py` 실행 → 새 `weights_int8.h`, `test_samples.h`
3. `gen_hls_scale.py` 실행 → 새 `weights_scale.h`
4. HLS 프로젝트를 반드시 reset/rebuild (`open_project -reset`)

가중치나 스케일이 바뀌었는데 HLS IP를 재합성하지 않으면 이전 모델이 그대로 합성되므로 주의해야 합니다.

## 7. 정확도를 올리고 싶다면

- epochs 증가 (5 → 10~15)
- 은닉 노드 증가 (32 → 64: 자원/추론 시간 증가)
- 학습률 스케줄링
- INT8 대신 INT16 가중치(정확도 ↑, 자원 ↑)
- per-channel 양자화 구현(난이도 ↑)

Basys3에서는 현재 784-32-10 INT8 조합이 가장 무난한 출발점입니다.


