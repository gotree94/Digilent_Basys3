# 03. Vitis HLS 2022.2 구현 및 검증

## 1. HLS 실행 전 확인

- Vivado/Vitis/Vitis HLS 버전이 2022.2인지 확인
- `python/quantize_export.py` 실행으로 헤더 3개 생성 확인
- `hls/src/weights_int8.h`, `weights_scale.h` 파일 존재 확인
- `run_hls.tcl`은 UTF-8 without BOM으로 저장

## 2. Top 함수와 인터페이스

`mnist_mlp(image, result)`가 top 함수입니다.

- `image`: `ap_memory` read port. BRAM에 저장된 784바이트 입력을 읽습니다.
- `result`: AXI-Lite slave register.
- `return`: AXI-Lite control register (`ap_start`, `ap_done`, `ap_idle`, `ap_ready`).

`ap_memory`를 AXI master로 착각하지 마세요. HLS가 생성한 native memory 신호를 Vivado BRAM Port B에 연결합니다.

## 3. HLS GUI에서 수행

1. Vitis HLS 2022.2 실행
2. Create New Project
3. Project name: `mnist_hls_prj`
4. Top Function: `mnist_mlp`
5. Add source: `src/mnist_mlp.cpp`
6. Include directory: `src`
7. Add testbench: `tb/tb_mnist_mlp.cpp`, include `src`, `tb`
8. Part: `xc7a35tcpg236-1`
9. Clock: 10 ns (100 MHz)
10. C Simulation 실행
11. C Synthesis 실행
12. Synthesis report에서 latency 및 자원 사용량 확인
13. Export RTL → IP Catalog

또는 명령행:

```bat
cd hls
vitis_hls -f run_hls.tcl
```

## 4. Tcl 자동 실행

Tcl은 프로젝트 생성, C simulation, C synthesis, IP export를 수행합니다. C Simulation이 실패하면 Tcl 실행도 중단되어야 하므로 첫 단계에서 실패 로그를 확인하세요.

## 5. C Simulation 통과 조건

정상 출력은 다음과 유사합니다.

```text
sample 0: predicted=... expected=...
...
C SIM PASS
```

테스트 샘플 5개가 모두 맞아야 `C SIM PASS`입니다. 학습 결과가 달라지면 테스트 label은 같아도 모델 예측이 달라질 수 있으므로, 5개 모두 정답이라는 조건이 과도하게 엄격할 수 있습니다. 실제로는 C 모델의 출력이 Python 양자화 모델과 일치하는지를 검증하는 것이 핵심입니다. 현재 TB는 간단한 정답 일치 검사이므로 필요하면 Python에서 예측값을 export하도록 확장하세요.

## 6. C Synthesis 확인

Synthesis report에서 다음 항목을 확인합니다.

- Estimated clock period가 10 ns 목표를 만족하는가
- Latency가 지나치게 크지 않은가
- DSP/LUT/FF/BRAM이 XC7A35T 범위에 있는가
- 메모리 포트 폭과 HLS 인터페이스가 의도와 일치하는가

## 7. IP Export

IP Catalog 형식으로 export합니다. `hls/ip_export/`에 IP 패키지가 생성됩니다. Vivado IP Repository에 해당 폴더를 추가합니다. export ZIP이 필요하면 HLS GUI의 Export RTL에서 ZIP으로 별도 저장합니다.

## 8. BOM 문제

Tcl 파일 첫 3바이트가 `EF BB BF`이면 UTF-8 BOM입니다. 일부 Tcl 환경에서 첫 명령 앞에 BOM이 붙어 오류가 납니다. VS Code 우측 하단 인코딩 메뉴 → Save with Encoding → UTF-8을 선택하고 BOM 없는 UTF-8로 저장하세요.
