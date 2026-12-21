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
│   └── README.md
└── vitis/
    └── src/
        └── main.c
```

## 생성된 결과물 요약

- MNIST 학습 완료: `python/model_float.npz`
- INT8 양자화 헤더: `hls/src/weights_int8.h`
- Q24 재양자화 상수: `hls/src/weights_scale.h` (`A1_INV_Q24 = 3017`)
- 테스트 샘플 헤더: `hls/tb/test_samples.h`
- 양자화 정확도(100 샘플): 0.96 (`python/quant_meta.json`)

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

