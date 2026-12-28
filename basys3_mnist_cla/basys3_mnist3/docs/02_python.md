# 02. PC 작업: Python 스크립트 01~05

## 0. 파일과 실행 순서
| 파일 | 하는 일 | 입력 | 출력 | 실행 시점 |
|---|---|---|---|---|
| 01_train.py | float 모델 학습 | MNIST | build/mnist_mlp.keras | 처음 |
| 02_convert_tflite.py | int8 변환 | .keras | build/mnist_int8.tflite | 01 다음 |
| 03_export_weights.py | C 헤더 생성 | .tflite | src/model_weights.h, test_vectors.h | 02 다음 |
| 04_verify.py | C 모델 검증 | .tflite, src/*.c | 불일치 영상 수 | 03 다음, HLS 전에 |
| 05_uart_send.py | 보드로 영상 전송 | MNIST 또는 PNG | 보드의 인식 결과 | 보드 프로그램 실행 후 |
| tflite_common.py | 03, 04 의 공통 함수 | | | 직접 실행하지 않음 |

모든 명령은 `python` 폴더에서 실행합니다.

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

## 6. C 모델 검증 : `python 04_verify.py`
03 에서 만든 가중치로 C 코드를 빌드해 실행하고, TFLite 출력과 비교합니다.
**gcc 가 필요합니다.** PowerShell 에서 `gcc --version` 이 동작하는지 먼저 확인하세요.

### Windows 에서 gcc 설치
`FileNotFoundError: [WinError 2]` 는 gcc 를 찾지 못했다는 뜻입니다.

Anaconda Prompt 에서:

    conda install -c conda-forge m2w64-gcc
    gcc --version

안 되면 MSYS2 를 사용합니다.
1. Anaconda Prompt: `winget install MSYS2.MSYS2`
2. **시작 메뉴의 MSYS2 UCRT64 창**: `pacman -S mingw-w64-ucrt-x86_64-gcc` (pacman 은 이 창에서만 동작)
3. Anaconda Prompt: `set PATH=C:\msys64\ucrt64\bin;%PATH%` 후 `gcc --version`

### 처리 순서
    load_test_q()  → test_q.bin ──→ mnist_pc(.exe) ──→ c_out.bin ─┐
                   └────────────→ TFLite(run_tflite) ──→ ref ─────┴→ 비교

### 코드 설명
| 코드 | 설명 |
|---|---|
| `_, q, y = load_test_q()` | 테스트 10,000장을 int8 로 변환(`q = pixel - 128`)하고 정답 y 를 받음 |
| `os.name == "nt"` | Windows 면 실행 파일 이름을 `mnist_pc.exe` 로 |
| `subprocess.run([... "gcc" ...], check=True)` | `main_pc.c` 와 `mnist_core.c` 를 함께 컴파일. 실패하면 즉시 중단 |
| `-Wno-unknown-pragmas`, `-Wno-unused-label` | HLS 용 `#pragma`, 루프 라벨에 대한 경고를 끔 |
| `q.tofile(...)` | 머리말 없는 바이너리로 저장. 영상 1장 = 784바이트 |
| `subprocess.run([exe, 입력, 출력])` | C 프로그램 실행. 영상 1장당 점수 10바이트를 기록 |
| `np.fromfile(...).reshape(-1, 10)` | [10000, 10] 배열로 읽음 |
| `(c_out != ref).any(axis=1).sum()` | 점수 10개 중 하나라도 다른 영상의 수 |
| `argmax(1) == y` | 정확도 계산 |
| `raise SystemExit(...)` | 불일치 0 이면 종료 코드 0, 아니면 1 |

C 코드를 파이썬에서 직접 호출하지 않고 **파일로 주고받는** 이유는, 추가 라이브러리 없이
Windows 와 Linux 에서 같게 동작하고 중간 파일을 열어 확인할 수 있기 때문입니다.

### 결과가 다를 때
03 을 다시 실행했는지 확인한 뒤, 03_c_model.md 의 requant, clamp 설명과 코드를 비교합니다.

## 7. 보드로 전송 : `python 05_uart_send.py`
05 는 보드에 `main_mb.c` 가 실행 중일 때 사용합니다(06_vitis.md). PC 에서만 진행하는 동안은 건너뜁니다.

    python 05_uart_send.py COM5 --index 0 --count 10    # 테스트 영상 0~9번
    python 05_uart_send.py COM5 --image my_digit.png    # 직접 쓴 글씨

COM 번호는 장치 관리자의 "포트(COM & LPT)" 에서 확인합니다. 시리얼 터미널은 닫고 실행하세요.

### 함수별 설명
**load_png(path)** : 손글씨 그림을 MNIST 형식으로 바꿉니다.

| 코드 | 설명 |
|---|---|
| `convert("L")` | 흑백 8비트 |
| `mean() > 127` 이면 `invert` | 흰 바탕을 검은 바탕으로 |
| `point(... p > 50 ...)` | 흐린 배경 잡음 제거 |
| `getbbox()`, `crop` | 글자 부분만 잘라냄. 빈 그림이면 종료 |
| `thumbnail((20, 20))` | 비율을 유지하며 20x20 이내로 축소(확대는 하지 않음) |
| `paste` | 28x28 검은 캔버스 중앙에 배치 |

**show(pix)** : 밝기를 문자 10단계로 바꿔 화면에 그립니다.

**send(port, pix)**

| 코드 | 설명 |
|---|---|
| `reset_input_buffer()` | 이전에 남은 수신 데이터 삭제 |
| `b"\xAA\x55" + ...` | 헤더 2바이트 + 픽셀 784바이트. 보드는 헤더로 시작 위치를 찾음 |
| `readline()` | 보드의 결과 한 줄을 수신. 3초 안에 없으면 "응답 없음" |

**메인 부분** : `argparse` 로 옵션을 읽고, 115200 bps 로 포트를 연 뒤 PNG 한 장 또는 테스트 영상을 순서대로 보냅니다.
TensorFlow 는 테스트 영상을 쓸 때만 불러옵니다.
