# 02. PC 학습과 INT8 양자화

## 1. 환경 준비

Python 3.10~3.12를 권장합니다. 이 프로젝트는 NumPy만 사용하므로 PyTorch/TensorFlow 설치는 필요하지 않습니다.

```bat
cd Basys3_MNIST_HLS_Complete\python
py -3.11 -m venv .venv
.venv\Scripts\activate
python -m pip install --upgrade pip
pip install -r requirements.txt
```

Linux라면 `python3 -m venv .venv`, `source .venv/bin/activate`를 사용합니다.

## 2. 학습

```bash
python train_mlp.py
```

스크립트가 MNIST gzip 파일을 `python/data/`에 다운로드하고 NumPy로 784-32-10 MLP를 학습합니다. 출력 파일:

- `python/model_float.npz`: W1, b1, W2, b2
- `python/data/x_test_100.npy`: 100개 입력 이미지, UINT8 0..255
- `python/data/y_test_100.npy`: 정답 label

네트워크 연결이 필요합니다. 다운로드 실패 시 네트워크/프록시를 먼저 확인하세요.

## 3. 양자화

```bash
python quantize_export.py
```

생성 파일:

- `hls/src/weights_int8.h`
- `hls/src/weights_scale.h`
- `hls/tb/test_samples.h`
- `python/quant_meta.json`

### 수치 표현

1. 입력 픽셀: `pixel_code ∈ [0,255]`, 실수 입력은 `pixel_code / 255`.
2. W1/W2: layer별 symmetric INT8, scale `sW = max(abs(W))/127`.
3. 1층 누산: `sum(pixel_code * W1_int8) + B1_int32`.
4. ReLU 후 hidden activation은 UINT8로 표현합니다. `sA1`은 학습 모델의 1층 활성값 최대치를 255로 나눈 값입니다.
5. Q24 상수는 `round(sW1/(255*sA1) * 2^24)`입니다.
6. 2층은 hidden UINT8 × W2 INT8 + B2 INT32로 계산합니다. Argmax는 logits의 절대 scale이 같으므로 정수 누산값으로 비교할 수 있습니다.

양자화 헤더는 반드시 현재 `model_float.npz`로부터 다시 생성하세요. 모델을 다시 학습했는데 헤더를 갱신하지 않으면 FPGA가 이전 가중치로 동작합니다.

## 4. 재생성 순서

```text
train_mlp.py
   └── model_float.npz
        └── quantize_export.py
             ├── weights_int8.h
             ├── weights_scale.h
             ├── test_samples.h
             └── quant_meta.json
```

타임스탬프를 확인해 학습 모델보다 양자화 헤더가 오래된 상태가 아닌지 확인합니다.

## 5. 정확도 해석

`quant_meta.json`에는 100개 테스트 이미지의 정수 모델 정확도가 기록됩니다. 100개 샘플은 빠른 회귀 테스트용이며 전체 MNIST test 10,000개 정확도를 대신하지 않습니다. float와 INT8 정확도가 다르면 학습, 스케일, rounding, clipping 순으로 점검합니다.
