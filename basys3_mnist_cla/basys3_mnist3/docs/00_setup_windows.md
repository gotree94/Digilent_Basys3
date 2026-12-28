# 00. 환경 설정 : Windows + Anaconda + Xilinx 2022.2

## 1. 창을 두 종류로 나눠 사용
| 작업 | 실행하는 곳 |
|---|---|
| Python 01~05, gcc | **Anaconda Prompt** (mnist 환경) |
| Vivado 2022.2, Vitis HLS 2022.2, Vitis 2022.2 | 시작 메뉴의 Xilinx 바로가기 |

Xilinx 도구에도 자체 Python 과 컴파일러가 있으므로 같은 창에서 섞어 쓰지 않습니다.

## 2. Anaconda 환경 만들기 (처음 한 번) : 
프로젝트 폴더(`environment.yml` 이 있는 곳)에서:

    conda env create -f environment.yml
    conda activate mnist
    gcc --version
    python -c "import tensorflow as tf; print(tf.__version__)"

`(base)` 대신 `(mnist)` 가 보이면 됩니다. 기존 base 환경은 바뀌지 않습니다.
다음부터는 `conda activate mnist` 만 실행합니다.

* m2w64-gcc가 안 잡히면(defaults에서 못 찾는 경우) 환경을 나눠서 만들 수 있습니다:
```
conda create -n mnist python=3.11 pip m2w64-gcc -c defaults
```

```
conda activate mnist
```

```
pip install "tensorflow>=2.16,<2.23" numpy pillow pyserial
```


## 3. Python 실행
    cd python
    python 01_train.py
    python 02_convert_tflite.py
    python 03_export_weights.py
    python 04_verify.py          # 다른 영상 수 0 확인
    python 05_uart_send.py COM5 --index 0     # 보드 실행 후



## 전체 흐름 요약

이 5개 스크립트는 **PC에서 MNIST MLP 모델을 학습/양자화하고, 그 결과를 C/HLS/보드(MicroBlaze) 구현과 같은 값으로 검증한 뒤, 실제 보드로 테스트 영상을 보내는 파이프라인**이다.

- 모델 구조: `784(28x28 입력) -> Dense(32, ReLU) -> Dense(10, logit)`
- 양자화 방식: TensorFlow Lite **Full Integer int8** (입력/출력 int8)
- 공통 경로/유틸: `python/tflite_common.py`
  - `ROOT/build/src` 경로 정의
  - `load_interpreter()`: `build/mnist_int8.tflite`를 `BUILTIN_REF` 기준으로 로드(기준 동작 확인용)
  - `load_test_q()`: MNIST 테스트셋을 int8 입력 형태로 변환 (`q = pixel - 128`)
  - `run_tflite()`: TFLite 추론 실행

---

## 01_train.py — 1단계: Keras MLP 학습

### 목적
MNIST 손글씨 숫자(0~9) 분류용 작은 MLP 모델을 학습하고 학습된 float 모델을 저장한다.

### 주요 동작
1. 난수 시드 고정: `tf.keras.utils.set_random_seed(1)` (재현성 목적)
2. MNIST 데이터 로드 (`tf.keras.datasets.mnist.load_data()`)
3. 전처리
   - `28x28` 이미지를 `784` 1차원 벡터로 펼침(`reshape(-1, 784)`)
   - 픽셀값 `0~255`를 `0.0~1.0`으로 정규화 (`/255.0`)
4. 모델 정의 (Keras Sequential)
   - `Input(shape=(784,))`
   - `Dense(32, activation="relu")` (은닉층)
   - `Dense(10)` (출력층, logit 출력; softmax는 손실함수에서 처리)
5. 컴파일
   - 옵티마이저: `adam`
   - 손실함수: `SparseCategoricalCrossentropy(from_logits=True)`
   - 지표: `accuracy`
6. 학습
   - `epochs=10`, `batch_size=128`, `validation_split=0.1`
7. 테스트셋 평가 후 정확도 출력
8. 모델 저장

### 입력
- MNIST 데이터셋 (TensorFlow/Keras가 자동 다운로드/로드)

### 출력/산출물
- `build/mnist_mlp.keras` (학습된 float Keras 모델)
- 콘솔 출력: `float 모델 테스트 정확도: ...`

### 비고
- `build/` 폴더가 없으면 자동 생성한다.
- 이후 단계(02)가 이 `.keras` 파일을 입력으로 사용한다.

---

## 02_convert_tflite.py — 2단계: float 모델을 Full Integer(int8) TFLite로 변환

### 목적
학습된 float 모델을 MCU/FPGA 친화적인 **int8 정수 전용 TFLite 모델**로 양자화 변환한다.

### 주요 동작
1. `build/mnist_mlp.keras` 로드
2. 대표 데이터셋(representative dataset) 준비
   - 학습 데이터 앞 500개 샘플을 `float32` 형태로 하나씩 yield
   - 양자화 시 활성값 범위(min/max) 추정(캘리브레이션)에 사용됨
3. TFLite 변환기 설정
   - `optimizations = [tf.lite.Optimize.DEFAULT]`
   - `representative_dataset = representative_data`
   - `target_spec.supported_ops = [TFLITE_BUILTINS_INT8]` (int8 내장 연산만 허용)
   - `inference_input_type = tf.int8`
   - `inference_output_type = tf.int8`
4. 변환 결과를 `.tflite` 파일로 저장

### 입력
- `build/mnist_mlp.keras`
- MNIST 학습 데이터(대표 데이터셋 생성용)

### 출력/산출물
- `build/mnist_int8.tflite` (Full Integer int8 TFLite 모델)
- 콘솔 출력: 생성된 파일 경로

### 비고
- 이 단계의 결과가 이후 C/HLS 구현이 따라가야 할 "기준 int8 모델"이 된다.
- 대표 데이터셋 품질/구성이 양자화 스케일에 영향을 줄 수 있다.

---

## 03_export_weights.py — 3단계: TFLite에서 가중치/양자화 파라미터를 C 헤더로 추출

### 목적
`mnist_int8.tflite` 내부의 가중치/바이어스/양자화 파라미터를 뽑아, C/HLS 코드에서 바로 포함할 수 있는 헤더 파일로 만든다.

### 주요 동작
1. TFLite 인터프리터 로드 (`tflite_common.load_interpreter()`)
2. 텐서/연산자 정보 읽기
   - `FULLY_CONNECTED` 연산 2개를 찾음 (Dense 2개에 대응)
3. 각 FC 레이어에서 추출
   - 가중치 `w` (`int8`, shape `[출력채널, 입력채널]`)
   - 바이어스 `b` (`int32`)
   - 입력/출력 zero-point (`zp`)
   - 스케일 정보(`input_scale`, `weight_scale`, `output_scale`)로부터 실수 배율 계산
4. 실수 배율을 정수 곱셈 + 시프트 형태로 변환
   - `quantize_multiplier(real)` 사용
   - `real = mult / 2^31 * 2^shift` 형태(정수 추론용)
   - per-tensor/per-channel 스케일 대응(스케일이 1개면 출력채널 수만큼 복제)
5. `src/model_weights.h` 자동 생성
   - `W1/B1/M1/S1`, `IN1_ZP/OUT1_ZP`
   - `W2/B2/M2/S2`, `IN2_ZP/OUT2_ZP`
   - `stdint.h` 기반 C 배열/매크로
6. C/HLS 검증용 테스트 벡터 헤더 생성 (`src/test_vectors.h`)
   - MNIST 테스트 데이터 20개 샘플 사용
   - `TV_IN`: int8 양자화 입력 (784바이트씩)
   - `TV_OUT`: TFLite 기준 int8 출력(10개씩)
   - `TV_LABEL`: 정답 라벨

### 입력
- `build/mnist_int8.tflite` (및 `tflite_common`을 통한 테스트셋 접근)

### 출력/산출물
- `src/model_weights.h` (가중치/바이어스/양자화 파라미터 C 헤더, 자동 생성)
- `src/test_vectors.h` (테스트 입력/기대 출력/라벨 C 헤더, 자동 생성)
- 콘솔 출력: 생성 파일 안내

### 비고
- `assert len(fc_ops) == 2` : Dense 2개 구조를 전제로 함.
- `assert l1["in_zp"] == -128` : 입력 양자화(zero-point) 가정 확인.
- 헤더는 자동 생성 파일이므로 수동 편집보다 스크립트 재실행으로 갱신하는 것이 안전하다.

---

## 04_verify.py — 4단계: C 모델 결과와 TFLite 결과 1바이트 단위 검증

### 목적
PC에서 컴파일한 C 구현(`main_pc.c` + `mnist_core.c`)의 추론 결과가 TFLite 기준 결과와 **완전히 동일한지** 확인한다.

### 주요 동작
1. 테스트셋 로드 (`load_test_q()`): float 원본, int8 양자화 입력 `q`, 라벨 `y`
2. C reference 실행 파일 컴파일 (`gcc`)
   - 소스: `src/main_pc.c`, `src/mnist_core.c`
   - 출력: `build/mnist_pc.exe` (Windows) 또는 `build/mnist_pc`
   - 옵션: `-O2 -Wall -Wno-unknown-pragmas -Wno-unused-label`
3. 전체 테스트 입력(10,000개)을 바이너리로 저장
   - `build/test_q.bin` (`int8`, 10000 x 784)
4. C 실행 파일 실행
   - 입력: `build/test_q.bin`
   - 출력: `build/c_out.bin` (예상 shape: 10000 x 10, `int8`)
5. TFLite 기준 결과 계산 (`run_tflite`)
6. 비교/리포트
   - `TFLite 정확도`
   - `C 모델 정확도`
   - `결과가 다른 영상 수: diff / 10000` (10개 로짓 벡터 중 하나라도 다르면 해당 샘플 불일치)
7. 불일치가 있으면 종료 코드 1 반환 (`raise SystemExit(0 if diff == 0 else 1)`)

### 입력
- `src/main_pc.c`, `src/mnist_core.c`, `src/model_weights.h`(컴파일 시 포함되는 구조)
- `build/mnist_int8.tflite` (TFLite 기준 결과 계산용)
- MNIST 테스트셋

### 출력/산출물
- `build/mnist_pc.exe` (또는 `mnist_pc`)
- `build/test_q.bin`
- `build/c_out.bin`
- 콘솔 출력: 정확도/불일치 개수

### 확인 포인트
- 문서의 "다른 영상 수 0 확인"은 이 스크립트의 `diff == 0`을 의미한다.
- 여기서 0이 나와야 C/HLS 쪽 구현이 TFLite 정수 추론과 바이트 수준으로 맞는다는 신뢰가 생긴다.

### 주의사항
- `gcc`가 PATH에 있어야 함(Windows에서는 Anaconda 환경 + `m2w64-gcc` 설치 전제).
- C 코드/헤더가 없거나 `model_weights.h`가 현재 모델과 안 맞으면 실패할 수 있다.

---

## 05_uart_send.py — 5단계: PC에서 Basys3로 영상 전송(UART) 후 추론 결과 확인

### 목적
PC에서 MNIST 샘플(또는 사용자 PNG)을 Basys3 보드로 UART 전송하고, 보드가 반환하는 추론 결과 문자열을 확인한다.

### 주요 동작
1. 명령행 인자 파싱
   - `port` (예: `COM5`, `/dev/ttyUSB1`)
   - `--index` (MNIST 테스트 이미지 시작 인덱스, 기본 0)
   - `--count` (연속 전송 개수, 기본 1)
   - `--image` (사용자 PNG 파일 경로; 지정 시 MNIST 대신 이 이미지 사용)
2. PNG 입력 모드(`--image`)일 때 전처리 (`load_png`)
   - 그레이스케일 변환
   - 배경이 밝으면 반전(흰 배경/검은 글씨 형태 보정)
   - 간단한 임계값 처리(노이즈 제거용)
   - 글자 영역 bbox crop
   - 20x20으로 축소 후 28x28 중앙 배치(검은 배경)
   - 최종적으로 MNIST 스타일 28x28 `uint8` 배열 생성
3. ASCII 미리보기 출력 (`show`)
   - 28x28 중 2줄마다 출력(콘솔에서 세로 비율 보정)
4. UART 전송 (`send`)
   - 시리얼 설정: `115200 baud`, `timeout=3s`
   - 입력 버퍼 초기화
   - 전송 프로토콜: `0xAA 0x55`(헤더 2바이트) + `픽셀 784바이트(uint8)`
   - 보드 응답 1줄 읽어 문자열로 반환
5. MNIST 모드(기본)
   - `tensorflow.keras.datasets.mnist` 테스트셋에서 이미지/정답 라벨을 가져와 순차 전송
   - 각 샘플에 대해 `정답`과 `보드 응답`을 함께 출력

### 입력
- 직렬 포트(COM 포트)로 연결된 Basys3 보드(펌웨어가 해당 UART 프로토콜 수신/응답해야 함)
- MNIST 테스트셋(기본 모드) 또는 사용자 PNG(`--image`)

### 출력/산출물
- 파일 산출물 없음 (보드와의 UART 송수신/콘솔 출력)
- 콘솔 출력: 이미지 ASCII 미리보기, 보드 응답 문자열

### 사용 예시
```bat
python 05_uart_send.py COM5 --index 0
python 05_uart_send.py COM5 --index 0 --count 10
python 05_uart_send.py COM5 --image my_digit.png
```

### 주의사항
- `pyserial`, `Pillow`, (기본 MNIST 모드 사용 시) `tensorflow`가 필요하다.
- 보드가 실행 중이어야 하고 COM 포트 번호가 맞아야 한다.
- 응답이 없으면 `응답 없음`으로 출력된다(타임아웃 3초).

---








## 4. Xilinx 2022.2
| 도구 | 용도 | 문서 |
|---|---|---|
| Vitis HLS 2022.2 | mnist_ip 생성 | 04_hls.md |
| Vivado 2022.2 | Block Design, 비트스트림 | 05_vivado.md |
| Vitis 2022.2 | MicroBlaze 프로그램 | 06_vitis.md |

- 작업 경로에는 한글과 공백을 넣지 않고 짧게 유지합니다(예: `C:\work\basys3_mnist`).
- HLS 를 명령줄로 실행할 때는 **Vitis HLS 2022.2 Command Prompt** 에서 프로젝트 폴더로 이동한 뒤
  `vitis_hls -f vivado\run_hls.tcl`
- Basys3 USB 케이블 하나로 다운로드(JTAG)와 UART 를 함께 사용합니다.
  보드가 인식되지 않으면 Xilinx 케이블 드라이버 설치를 확인합니다.
