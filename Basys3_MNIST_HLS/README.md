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
│   ├── train_mlp.py                   # MNIST MLP 학습 + 가중치 저장
│   ├── quantize_export.py             # INT8 양자화 + HLS 헤더 생성
│   ├── gen_hls_scale.py               # 재양자화 스케일 상수 생성
│   ├── model_float.npz                # 학습된 float 가중치 (생성됨)
│   ├── quant_meta.json                # 양자화 스케일 정보 (생성됨)
│   └── data/                          # MNIST 원본 gz / 테스트 샘플 (생성됨)
├── hls/
│   ├── run_hls.tcl                    # Vitis HLS 2022.2 실행 스크립트
│   ├── src/
│   │   ├── mnist_mlp.h/.cpp           # HLS Top (INT8 추론)
│   │   ├── weights_int8.h             # 양자화 가중치 (생성됨)
│   │   └── weights_scale.h            # 재양자화 상수 (생성됨)
│   └── tb/
│       ├── test_samples.h             # 테스트 샘플 (생성됨)
│       └── tb_mnist_mlp.cpp           # C 시뮬레이션 TB
├── vivado/                            # Block Design 메모/스크립트 (문서 참조)
└── vitis/
    └── src/main.c                     # MicroBlaze 펌웨어 템플릿
```

---

## 4. 빠른 시작 (요약)

### 4-1. Python (학습/양자화) - 이미 생성된 파일 포함
```bat
cd C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\python
C:\Python314\python.exe train_mlp.py
C:\Python314\python.exe quantize_export.py
C:\Python314\python.exe gen_hls_scale.py
```

이미 이 패키지에는 아래가 생성되어 있습니다.
- `python/model_float.npz`
- `hls/src/weights_int8.h`
- `hls/src/weights_scale.h`
- `hls/tb/test_samples.h`

### 4-2. Vitis HLS 2022.2
```bat
cd C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\hls
vitis_hls -f run_hls.tcl
```
확인 순서: C Simulation → C Synthesis → (선택) Co-sim → Export RTL

### 4-3. Vivado 2022.2
1. Basys3 MicroBlaze Block Design 생성
2. `AXI GPIO`, `AXI Uartlite`, `AXI BRAM Controller + BRAM`, `AXI Timer` 추가
3. HLS에서 export한 `mnist_mlp` IP를 IP Repository에 추가
4. `image` 포트를 BRAM 컨트롤러가 접근하는 BRAM에 연결
5. `s_axilite`를 MicroBlaze에 연결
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
- `python/gen_hls_scale.py` 실행 완료: `A1_INV_Q24 = 3017`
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

