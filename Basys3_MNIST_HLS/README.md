# Basys3 MNIST NPU (Vitis HLS 2022.2)

이 프로젝트는 **Digilent Basys3(XC7A35T)** 에서 **MNIST 숫자 인식 추론 가속기**를 Vitis HLS 2022.2로 구현하는 학습용 템플릿입니다.

> 요약: PC에서 학습/양자화 → HLS로 INT8 MLP 추론 IP 생성 → Vivado에서 MicroBlaze와 연결 → Vitis 펌웨어에서 이미지 전달/추론/결과 출력

Basys3는 Zynq(PS+PL) 보드가 아니라 **PL 전용 + MicroBlaze 소프트CPU** 환경이므로, 여기서는 범용 NPU가 아니라 **MNIST 전용 소형 추론 가속기(NPU 스타일 IP)** 를 다룹니다.

---

## 1. 현실적인 목표

- 모델: **MLP 784-32-10** (은닉층 32개)
- 데이터 타입: **INT8 가중치 / UINT8 입력 / INT32 누적**
- 동작: **추론(inference)만** 수행 (학습은 PC)
- 인터페이스: `s_axilite`(제어/결과) + `bram`(입력 이미지 버퍼)
- 제어: MicroBlaze 펌웨어가 이미지 쓰기, IP 시작, 결과 읽기

## 2. 자원 관점

| 항목 | Basys3(XC7A35T) | 이 프로젝트 접근 |
|---|---|---|
| DSP | 약 90개 | 784×32 MAC을 시간 분할로 처리 |
| BRAM | 약 1.8Mb | 784B 이미지 버퍼 + 가중치(약 26KB) 수용 가능 |
| 외부 DDR | 없음(기본 구성) | BRAM 중심 설계 |
| CPU | MicroBlaze | AXI-Lite로 IP 제어 |

---

## 3. 폴더 구조

```text
Basys3_MNIST_HLS/
├── README.md                          # 이 문서
├── docs/
│   ├── 01_Concept_and_Architecture.md
│   ├── 02_Python_Training_and_Quantization.md
│   ├── 03_Vitis_HLS_Implementation.md
│   ├── 04_Vivado_Integration_Guide.md
│   └── 05_Vitis_Firmware_and_Demo.md
├── python/
│   ├── train_mlp.py                   # [소스] MNIST MLP 학습 + 가중치 저장
│   ├── quantize_export.py             # [소스] INT8 양자화 + HLS 헤더 생성
│   ├── gen_hls_scale.py               # [소스] 재양자화 스케일 상수 생성
│   ├── send_uart_image.py             # [소스] PC → UART 이미지 전송
│   ├── model_float.npz                # [생성] 학습된 float 가중치 (W1,b1,W2,b2)
│   ├── quant_meta.json                # [생성] 양자화 스케일/정확도 정보
│   └── data/                          # [생성] MNIST 원본 gz / 테스트 샘플 npy
├── hls/
│   ├── run_hls.tcl                    # [소스] Vitis HLS 2022.2 실행 스크립트
│   ├── src/
│   │   ├── mnist_mlp.h/.cpp           # [소스] HLS Top (INT8 추론, 재학습 시 안 바꿈)
│   │   ├── weights_int8.h             # [생성] 양자화 가중치 (quantize_export.py)
│   │   └── weights_scale.h            # [생성] Q24 재양자화 상수 (gen_hls_scale.py)
│   └── tb/
│       ├── test_samples.h             # [생성] 테스트 샘플 5개 (quantize_export.py)
│       └── tb_mnist_mlp.cpp           # [소스] C 시뮬레이션 TB
├── vivado/
│   ├── export.zip                     # [생성] HLS Export RTL 결과 (IP Catalog 패키지)
│   └── README.md                      # Block Design 연결 메모
└── vitis/
    └── src/main.c                     # [소스] MicroBlaze 펌웨어 템플릿
```

> `[소스]`는 직접 작성/수정하는 코드, `[생성]`은 Python 또는 HLS가 만들어 내는 산출물입니다. 자세한 구분은 `docs/06_File_Inventory.md`를 참고하세요.

---

## 4. 빠른 시작 (요약)

### 4-1. Python (학습/양자화) - "미리 생성된 파일"의 의미

```bat
cd C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\python
C:\Python314\python.exe train_mlp.py
C:\Python314\python.exe quantize_export.py
C:\Python314\python.exe gen_hls_scale.py
```

이 패키지를 받았을 때 아래 파일이 **이미 들어 있는 것**은 "수정 불가한 고정 마스터"라는 뜻이 아니라, **배포 전에 위 3개 스크립트를 미리 실행해 둔 산출물**이라는 뜻입니다.

| 단계 | 실행 스크립트 | 입력 | 생성되는 파일 |
|---|---|---|---|
| ① 학습 | `train_mlp.py` | `python/data/*.gz` | `python/model_float.npz`, `data/x_test_100.npy`, `data/y_test_100.npy` |
| ② 양자화 | `quantize_export.py` | **`model_float.npz`**, `x_test_100.npy` | `hls/src/weights_int8.h`, `hls/tb/test_samples.h`, `python/quant_meta.json` |
| ③ 스케일 | `gen_hls_scale.py` | **`quant_meta.json`** | `hls/src/weights_scale.h` (`A1_INV_Q24`) |

즉 의존성은 **`model_float.npz` → `weights_int8.h` / `test_samples.h` / `quant_meta.json` → `weights_scale.h`** 순서입니다.

- `hls/src/mnist_mlp.h`, `mnist_mlp.cpp`, `hls/tb/tb_mnist_mlp.cpp`는 **생성 파일이 아니라 고정 소스**입니다. 재학습해도 내용을 바꾸지 않습니다.
- **`model_float.npz`를 새로 생성했다면 반드시 ②③도 이어서 실행해야 합니다.** ①만 다시 돌리고 ②③을 건너뛰면 `hls/src/weights_int8.h`는 예전 모델 가중치로 남아 HLS가 엉뚱한 모델을 합성합니다.
- 재생성 여부는 **파일 타임스탬프 순서**로 확인합니다. `model_float.npz` ≤ `weights_int8.h` ≤ `weights_scale.h` 이면 같은 모델로 맞춰진 상태입니다. 현재 패키지(2026-12-22 재생성분)는 `model_float.npz`(09:45:28) → `weights_int8.h`(09:45:47) → `weights_scale.h`(09:45:54)로 일치하며, 실측 `A1_INV_Q24 = 3016`입니다. (예전 문서의 `3017`은 이전 모델 값)

상세 설명은 `docs/02_Python_Training_and_Quantization.md`의 "미리 생성된 파일" 항목을 참고하세요.

### 4-2. Vitis HLS 2022.2
```bat
cd C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\hls
vitis_hls -f run_hls.tcl
```
확인 순서: C Simulation → C Synthesis → (선택) Co-sim → Export RTL

> **Tcl BOM 주의:** `run_hls.tcl`이 UTF-8 **BOM(`EF BB BF`)** 을 가지고 있으면 Vitis HLS 2022.2가 첫 줄을 명령으로 읽어 `invalid command name "癤¿#"` 오류로 바로 종료합니다(`hls/vitis_hls.log`에 기록됨). **UTF-8 without BOM** 으로 저장한 뒤 다시 실행하세요(방법은 `docs/03_Vitis_HLS_Implementation.md` 8장).

`export_design -format ip_catalog -output ./ip_export`는 `hls/ip_export/` 폴더에 IP 카탈로그를 만들고, HLS GUI의 **Export RTL → Export as Zip** 을 쓰면 `vivado/export.zip` 같은 zip이 만들어집니다. **현재 이 패키지에 실제로 들어 있는 HLS export 결과는 `vivado/export.zip`** 입니다(`component.xml` + `hdl/verilog/mnist_mlp.v` + 드라이버 포함).

### 4-3. Vivado 2022.2
1. Basys3 MicroBlaze Block Design 생성
2. `AXI GPIO`, `AXI Uartlite`, `AXI BRAM Controller + BRAM`, `AXI Timer` 추가
3. HLS에서 export한 `mnist_mlp` IP를 IP Repository에 추가 → **`vivado/export.zip`을 먼저 압축 해제**한 폴더를 등록합니다 (상세 절차: `docs/04_Vivado_Integration_Guide.md` 6장)
4. `image` 포트를 BRAM 컨트롤러가 접근하는 BRAM에 연결
5. `s_axi_CTRL`을 MicroBlaze에 연결
6. Bitstream 생성 → XSA export

### 4-4. Vitis 2022.2
1. XSA로 Platform 생성
2. Application 생성 후 `vitis/src/main.c` 복사
3. `xparameters.h` 기준으로 베이스주소/Device ID 수정
4. 빌드/실행 → UART로 예측 숫자 확인

---

## 5. 현재 포함된 모델 성능

학습 설정: 784-32-10 MLP, 5 epochs, SGD lr=0.1, batch=256

- Float 모델 test accuracy: 약 **92.7%**
- INT8 양자화 경로(100개 테스트 샘플): 약 **96%**

> 참고: 양자화 재현 방식과 샘플 수에 따라 수치는 달라질 수 있습니다. 생성된 `quant_meta.json`을 확인하세요.

---

## 6. 파일/검증 상태

- `python/train_mlp.py` 실행 완료: MNIST 원본 gz 다운로드 및 MLP 학습 완료
- `python/quantize_export.py` 실행 완료: INT8 가중치/테스트 샘플 헤더 생성 완료
- `python/gen_hls_scale.py` 실행 완료: `A1_INV_Q24 = 3016` (`quant_meta.json`의 `sA1 = 5562.03937...` 기준)
- `hls/tb/tb_mnist_mlp.cpp` 로컬 g++ 검증 완료: 5개 샘플 모두 `TEST PASS`

생성된 모델/양자화 요약:
- Float test accuracy: 약 92.7%
- INT8 양자화 경로(100 샘플): 96%
- 상세 파일 목록: `docs/06_File_Inventory.md`

## 7. 다음 문서

상세한 내용은 `docs/`를 순서대로 읽으세요.

1. `docs/01_Concept_and_Architecture.md` - NPU 개념/아키텍처/자원 분석
2. `docs/02_Python_Training_and_Quantization.md` - 학습/양자화/헤더 생성
3. `docs/03_Vitis_HLS_Implementation.md` - HLS 코드/프라그마/인터페이스 해설
4. `docs/04_Vivado_Integration_Guide.md` - Block Design 연결 방법
5. `docs/05_Vitis_Firmware_and_Demo.md` - 펌웨어/데모/확장 과제
6. `docs/06_File_Inventory.md` - 생성 파일 목록/검증 상태

