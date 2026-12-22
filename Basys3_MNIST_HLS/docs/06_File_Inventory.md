# 코드 및 자료 인벤토리

아래는 `C:\Users\Administrator\Desktop\Basys3_MNIST_HLS`에 실제로 생성된 파일 목록입니다. 이 문서는 프로젝트 패키지의 구성을 빠르게 확인하기 위한 목록입니다.

```text
Basys3_MNIST_HLS/
├── README.md
├── docs/
│   ├── 01_Concept_and_Architecture.md
│   ├── 02_Python_Training_and_Quantization.md
│   ├── 03_Vitis_HLS_Implementation.md
│   ├── 04_Vivado_Integration_Guide.md
│   ├── 05_Vitis_Firmware_and_Demo.md
│   └── 06_File_Inventory.md
├── python/
│   ├── train_mlp.py
│   ├── quantize_export.py
│   ├── gen_hls_scale.py
│   ├── send_uart_image.py
│   ├── model_float.npz
│   ├── quant_meta.json
│   └── data/
│       ├── train-images-idx3-ubyte.gz
│       ├── train-labels-idx1-ubyte.gz
│       ├── t10k-images-idx3-ubyte.gz
│       ├── t10k-labels-idx1-ubyte.gz
│       ├── x_test_100.npy
│       └── y_test_100.npy
├── hls/
│   ├── run_hls.tcl
│   ├── src/
│   │   ├── mnist_mlp.h
│   │   ├── mnist_mlp.cpp
│   │   ├── weights_int8.h
│   │   └── weights_scale.h
│   └── tb/
│       ├── test_samples.h
│       └── tb_mnist_mlp.cpp
├── vivado/
│   ├── export.zip                     # HLS Export RTL 결과 (component.xml 포함)
│   ├── README.md
│   ├── ip_user_files/                 # Vivado 자동 생성
│   └── managed_ip_project/            # Vivado 자동 생성
└── vitis/
    └── src/
        └── main.c
```

## 생성된 결과물 요약

- MNIST 학습 완료: `python/model_float.npz`
- INT8 양자화 헤더: `hls/src/weights_int8.h`
- Q24 재양자화 상수: `hls/src/weights_scale.h` (`A1_INV_Q24 = 3016`)
- 테스트 샘플 헤더: `hls/tb/test_samples.h`
- 양자화 정확도(100 샘플): 0.96 (`python/quant_meta.json`)
- HLS Export RTL 결과: `vivado/export.zip` (`xilinx.com:hls:mnist_mlp:1.0` IP Catalog 패키지)

## "[소스]"와 "[생성]" 구분

패키지에 처음부터 들어 있던 `hls/src/weights_int8.h`, `weights_scale.h`, `hls/tb/test_samples.h`, `python/model_float.npz` 등은 **배포 전에 Python 파이프라인을 돌려 미리 생성해 둔 산출물**입니다. 고정 원본이 아니라 재생성 가능한 파일이며, `model_float.npz`를 새로 만들었다면 뒤의 단계도 순서대로 다시 돌려야 합니다.

| 구분 | 파일 | 만드는 주체 |
|---|---|---|
| **[소스]** | `python/train_mlp.py`, `quantize_export.py`, `gen_hls_scale.py`, `send_uart_image.py` | 직접 작성 |
| **[소스]** | `hls/src/mnist_mlp.h`, `mnist_mlp.cpp`, `hls/tb/tb_mnist_mlp.cpp`, `hls/run_hls.tcl` | 직접 작성 (재학습 시 안 바꿈) |
| **[소스]** | `vitis/src/main.c`, `README.md`, `docs/*.md` | 직접 작성 |
| **[생성]** | `python/model_float.npz`, `data/*.npy`, `data/*.gz` | `train_mlp.py` |
| **[생성]** | `hls/src/weights_int8.h`, `hls/tb/test_samples.h`, `python/quant_meta.json` | `quantize_export.py` (입력: `model_float.npz`) |
| **[생성]** | `hls/src/weights_scale.h` | `gen_hls_scale.py` (입력: `quant_meta.json`) |
| **[생성]** | `hls/ip_export/` 또는 `vivado/export.zip` | Vitis HLS `export_design` / Export RTL |
| **[생성]** | `vivado/ip_user_files/`, `vivado/managed_ip_project/` | Vivado가 IP 사용 시 자동 생성 |

**타임스탬프 규칙:** `model_float.npz` ≤ `weights_int8.h` ≤ `weights_scale.h` ≤ `export.zip` 순이어야 최근 모델이 전 체인에 반영된 상태입니다.

> **현재 따라하기 주의 2가지:** `hls/run_hls.tcl`에 UTF-8 BOM이 있어 그대로 실행하면 `invalid command name "癤¿#"` 오류가 납니다(UTF-8 without BOM으로 저장). 또한 Vivado IP Repository에는 `vivado/export.zip`을 **압축 해제한 폴더**를 등록해야 합니다(자세히 `docs/04_Vivado_Integration_Guide.md` 6장).

## main.c 주의사항

`vitis/src/main.c`는 템플릿 코드입니다. 아래 매크로는 실제 Vivado/XSA 환경에 맞게 수정해야 합니다.

- `XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR`
- `XPAR_AXI_BRAM_CTRL_IMG_BASEADDR`
- `XPAR_TMRCTR_0_DEVICE_ID` (타이머 미사용 시 관련 코드 제거 가능)
- `XMNIST_CTRL_PRED`, `XMNIST_CTRL_SCORES_0` (생성된 `xmnist_mlp_hw.h` 확인)

## 다음 작업 순서

1. HLS: `vitis_hls -f run_hls.tcl`
2. Vivado: HLS IP + BRAM + MicroBlaze block design 구성
3. Vitis: `vitis/src/main.c`를 앱 소스로 사용하고 주소 수정
4. 보드: UART로 예측 숫자 확인

## 로컬 검증 결과

`hls/tb/tb_mnist_mlp.cpp`를 MinGW g++로 빌드해 실행한 결과:

```text
sample 0 label=7 pred=7  [OK]
sample 1 label=2 pred=2  [OK]
sample 2 label=1 pred=1  [OK]
sample 3 label=0 pred=0  [OK]
sample 4 label=4 pred=4  [OK]
TEST PASS
```

빌드 산출물: `assets/tb_mnist_mlp.exe`

> 참고: 이 검증은 C 알고리즘 경로 확인용입니다. 실제 Vitis HLS 2022.2 `csim_design` 결과와 동일한 의미이며, RTL/Co-sim 및 Vivado 구현은 별도로 수행해야 합니다.

