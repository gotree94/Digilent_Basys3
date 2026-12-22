# 02. PC 작업: 학습 → int8 변환 → 가중치 추출

## 1. 환경 준비 (Windows PowerShell 기준)
    cd basys3_mnist\python
    python -m venv .venv
    .venv\Scripts\Activate.ps1          # Linux: source .venv/bin/activate
    pip install -r requirements.txt

가상환경(venv)을 쓰면 다른 프로젝트의 TensorFlow 버전과 섞이지 않습니다.
첫 실행 때 MNIST 를 내려받으므로 인터넷이 필요합니다.

## 2. 학습 : `python 01_train.py`
| 코드 | 이유 |
|---|---|
| `set_random_seed(1)` | 실행할 때마다 결과가 크게 달라지지 않게 함 |
| `reshape(-1, 784) / 255.0` | Dense 는 1차원 입력. 0~1 범위가 학습이 잘 됨 |
| `Dense(32, relu)` | ReLU 는 하드웨어에서 비교기 하나로 구현 |
| `Dense(10)` (softmax 없음) | 손실함수에 `from_logits=True` 를 주면 학습 결과는 동일 |
| `model.save(...keras)` | 다음 단계에서 불러옴 |

결과: 테스트 정확도 약 96%.

## 3. 변환 : `python 02_convert_tflite.py`
| 설정 | 의미 |
|---|---|
| `Optimize.DEFAULT` | 양자화 사용 |
| `representative_dataset` | 실제 입력을 흘려 **중간값의 범위**를 측정 → 활성값 scale 결정 |
| `TFLITE_BUILTINS_INT8` | int8 로 못 바꾸는 연산이 있으면 오류 발생(float 혼입 방지) |
| `inference_input/output_type = int8` | 입출력까지 정수. FPGA 에 float 이 필요 없음 |

대표 데이터는 학습 데이터를 씁니다. 테스트 데이터는 평가용으로 남겨 둡니다.
`build/mnist_int8.tflite` 를 https://netron.app 에서 열면 층, scale, zero point 를 볼 수 있습니다.

## 4. 가중치 추출 : `python 03_export_weights.py`
1. `_get_ops_details()` 로 FULLY_CONNECTED 연산을 찾고, 각 연산의 입력 텐서 `[x, w, b]` 와 출력을 얻습니다.
   (밑줄로 시작하는 비공개 API 라 TensorFlow 버전이 바뀌면 달라질 수 있습니다.)
2. `w` 는 `[출력수, 입력수]` 배열입니다. 그래서 C 에서 `W1[j*784 + i]` 로 읽습니다.
3. `quantize_multiplier()` : `math.frexp` 로 실수 M 을 `0.5~1 사이 값 × 2^shift` 로 나누고,
   앞부분에 2^31 을 곱해 int32 `mult` 로 만듭니다.
4. 가중치 scale 이 하나뿐이면(per-tensor) 뉴런 수만큼 복사해 C 코드를 한 형태로 유지합니다.
5. `model_weights.h`(가중치)와 `test_vectors.h`(입력 20장 + TFLite 정답)를 만듭니다.

`static const` 배열로 만드는 이유: HLS 는 이를 **ROM(BRAM)** 으로, MicroBlaze 는 읽기 전용 데이터로 배치합니다.
별도의 가중치 전송 절차가 필요 없습니다. 대신 모델을 바꾸면 HLS 합성부터 다시 해야 합니다.

## 5. tflite_common.py
- `BUILTIN_REF` : 속도 최적화 커널 대신 기준 커널을 사용해 비교 기준을 고정합니다.
- TensorFlow 2.20 이상에서는 `tf.lite.Interpreter` 가 곧 LiteRT 로 옮겨진다는 경고가 나옵니다.
  경고이며 `requirements.txt` 의 버전 범위에서는 그대로 사용합니다.
