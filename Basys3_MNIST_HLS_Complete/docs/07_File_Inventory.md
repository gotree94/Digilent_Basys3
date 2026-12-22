# 07. 파일 목록과 생성 규칙

| 파일 | 구분 | 생성/수정 시점 |
|---|---|---|
| `python/train_mlp.py` | 소스 | 학습 코드 |
| `python/model_float.npz` | 생성 | train_mlp.py |
| `python/data/*.gz` | 생성/캐시 | train_mlp.py 다운로드 |
| `python/data/x_test_100.npy` | 생성 | train_mlp.py |
| `python/data/y_test_100.npy` | 생성 | train_mlp.py |
| `python/quantize_export.py` | 소스 | 양자화 코드 |
| `python/quant_meta.json` | 생성 | quantize_export.py |
| `hls/src/weights_int8.h` | 생성 | quantize_export.py |
| `hls/src/weights_scale.h` | 생성 | quantize_export.py |
| `hls/tb/test_samples.h` | 생성 | quantize_export.py |
| `hls/src/mnist_mlp.cpp/.h` | 소스 | HLS top |
| `hls/tb/tb_mnist_mlp.cpp` | 소스 | C testbench |
| `hls/run_hls.tcl` | 소스 | HLS flow |
| `vivado/*` | 소스/설정 | Vivado 설계자가 생성/수정 |
| `vitis/src/main.c` | 소스 템플릿 | Vitis firmware |

`model_float.npz`, 양자화 헤더, HLS IP export, XSA, bitstream, ELF는 환경에 따라 달라지는 생성 산출물이며 소스와 구분해서 관리합니다.
