# 00. 환경 설정 : Windows + Anaconda + Xilinx 2022.2

## 1. 창을 두 종류로 나눠 사용
| 작업 | 실행하는 곳 |
|---|---|
| Python 01~05, gcc | **Anaconda Prompt** (mnist 환경) |
| Vivado 2022.2, Vitis HLS 2022.2, Vitis 2022.2 | 시작 메뉴의 Xilinx 바로가기 |

Xilinx 도구에도 자체 Python 과 컴파일러가 있으므로 같은 창에서 섞어 쓰지 않습니다.

## 2. Anaconda 환경 만들기 (처음 한 번)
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
