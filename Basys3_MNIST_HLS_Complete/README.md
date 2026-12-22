# Basys3 MNIST 전용 추론 가속기 — Vitis HLS / Vivado / Vitis 2022.2

이 프로젝트는 Digilent Basys3 (Artix-7 XC7A35T, 외부 DDR 없음)에 MNIST 28×28 숫자 분류기를 구현하기 위한 **재현 가능한 학습용 기준 프로젝트**입니다.

## 구현 목표

- PC: MNIST MLP 학습, INT8 가중치 양자화 및 C 헤더 생성
- Vitis HLS 2022.2: `784 → 32 → 10` 정수 추론 커널을 RTL IP로 합성
- Vivado 2022.2: MicroBlaze + AXI BRAM Controller + true dual-port BRAM + HLS IP
- Vitis 2022.2: MicroBlaze 펌웨어가 UART 명령으로 이미지 입력, 추론 시작, 결과 반환
- 보드: Basys3 / XC7A35T-1CPG236C

> 주의: 이 저장소는 **소스 프로젝트**입니다. HLS export ZIP, bitstream, XSA는 각자 설치된 AMD/Xilinx 도구에서 생성해야 합니다. 이 파일 묶음에는 실제 생성되지 않은 산출물을 포함한 것처럼 표시하지 않습니다.

## 중요한 설계 결정

HLS의 `ap_memory` 인터페이스는 AXI BRAM Controller의 AXI 포트에 직접 연결하는 인터페이스가 아닙니다. 이 프로젝트는 **True Dual Port BRAM**을 사용합니다.

- BRAM Port A: AXI BRAM Controller ↔ MicroBlaze (AXI)
- BRAM Port B: HLS `image` 메모리 포트 (native BRAM signals)
- HLS IP의 `image_address0`, `image_ce0`, `image_q0`는 Port B의 address, enable, read data에 연결
- HLS가 이미지 버퍼를 읽는 동안 MicroBlaze는 해당 버퍼를 수정하지 않습니다.

이 구성을 사용하면 HLS IP가 784바이트 이미지 버퍼를 읽을 수 있고 MicroBlaze는 AXI를 통해 동일 BRAM에 이미지를 쓸 수 있습니다.

## 폴더 구조

```text
Basys3_MNIST_HLS_Complete/
├── README.md
├── docs/
│   ├── 01_Architecture_and_Signals.md
│   ├── 02_PC_Training_and_Quantization.md
│   ├── 03_HLS_Build_and_Verification.md
│   ├── 04_Vivado_MicroBlaze_Integration.md
│   ├── 05_Vitis_Firmware_and_UART.md
│   ├── 06_Debugging_and_Validation.md
│   └── 07_File_Inventory.md
├── python/
│   ├── requirements.txt
│   ├── train_mlp.py
│   ├── quantize_export.py
│   └── data/                 # MNIST gzip 및 평가 샘플이 생성됨
├── hls/
│   ├── run_hls.tcl
│   ├── src/mnist_mlp.h
│   ├── src/mnist_mlp.cpp
│   └── tb/tb_mnist_mlp.cpp
├── vivado/
│   ├── basys3_master.xdc
│   └── README.md
└── vitis/src/main.c
```

## 도구 버전

이 가이드는 **Vivado 2022.2 / Vitis 2022.2 / Vitis HLS 2022.2** 기준입니다. Vivado와 Vitis의 릴리스가 다르면 플랫폼/XSA 및 IP 호환성 문제가 발생할 수 있으므로 우선 버전을 맞추세요.

## 단계별 성공 기준

| 단계 | 실행 | 통과 조건 |
|---|---|---|
| 1 | Python 학습 | `model_float.npz` 생성, test accuracy 출력 |
| 2 | 양자화/export | `weights_int8.h`, `test_samples.h`, `quant_meta.json` 생성 |
| 3 | HLS C Simulation | 테스트벤치에서 모든 샘플 PASS |
| 4 | HLS C Synthesis | latency / BRAM / DSP / LUT 보고서 생성 |
| 5 | Vivado | DRC 통과, bitstream 생성 |
| 6 | Vitis | MicroBlaze ELF 빌드 성공 |
| 7 | 보드 UART | `PRED digit` 응답 및 PC 정답과 비교 |

## 빠른 실행 (Windows)

Python 3.10~3.12 권장. Python 3.14는 일부 패키지/도구 호환성을 확인해야 합니다.

```bat
cd python
py -3.11 -m venv .venv
.venv\Scripts\activate
python -m pip install --upgrade pip
pip install -r requirements.txt
python train_mlp.py
python quantize_export.py
```

HLS 명령 프롬프트에서 프로젝트 루트로 이동한 뒤:

```bat
cd hls
vitis_hls -f run_hls.tcl
```

C Simulation → C Synthesis → Export RTL 순서로 확인합니다. C/RTL Co-simulation은 선택 사항이며, 첫 성공 목표에서는 C Simulation과 C Synthesis를 먼저 통과시키세요.

## 반드시 알아둘 점

1. Basys3는 Zynq가 아닙니다. Zynq PS용 예제나 ZynqMP용 플랫폼을 만들면 안 됩니다.
2. MicroBlaze는 Vivado Block Design 안에서 구성합니다.
3. `xparameters.h`의 주소/매크로는 Vivado Address Editor와 Vitis 플랫폼이 생성한 값이 기준입니다. 주소를 임의로 복사하지 마세요.
4. HLS `image` 포트는 AXI-Lite가 아닙니다. Dual-port BRAM Port B에 native memory 신호로 연결해야 합니다.
5. 이 저장소의 UART 펌웨어는 AXI Uartlite를 가정합니다. Basys3 USB-UART의 FPGA 핀 연결과 XDC를 확인해야 합니다.
6. 학습 모델 정확도는 실행 환경/초기화/학습 결과에 따라 달라집니다. 생성된 `quant_meta.json`의 측정값을 최종 기준으로 삼으세요.

자세한 순서는 `docs/`의 01부터 읽으세요.
