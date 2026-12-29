# Basys3 MNIST : Python → C → HLS → Vivado → Vitis

MLP(784-32-10) int8 모델을 Basys3의 MicroBlaze + HLS IP 로 실행하는 프로젝트입니다.
도구: Vivado / Vitis HLS / Vitis 2022.2, Windows + Anaconda (Python 3.11)

## 읽는 순서
| 문서 | 내용 | 끝나면 확인할 것 |
|---|---|---|
| docs/00_setup_windows.md | Anaconda 환경, Xilinx 2022.2 | (mnist) 환경에서 gcc 동작 |
| docs/01_overview.md | 전체 흐름, 양자화 원리 | 왜 이 순서인지 이해 |
| docs/02_python.md | 학습, TFLite 변환, 가중치 추출 | src/model_weights.h 생성 |
| docs/03_c_model.md | 정수 C 기준 모델 | 10,000장 불일치 0 |
| docs/04_hls.md | Vitis HLS 로 IP 만들기 | C/RTL Cosim PASS |
| docs/05_vivado.md | Block Design, 비트스트림 | WNS ≥ 0, XSA 생성 |
| docs/06_vitis.md | MicroBlaze 응용, 실행 | sw/hw 결과 일치 |
| docs/07_troubleshooting.md | 문제 해결 | |

## 폴더
    python/   01~05 단계 스크립트
    src/      C / HLS / MicroBlaze 소스
    vivado/   XDC, HLS 실행 Tcl(선택)
    docs/     설명 문서
    build/    실행 중 생성되는 파일
    environment.yml   Anaconda 환경 정의

## 검증 범위 (중요)
| 항목 | 상태 |
|---|---|
| Python 01~04 (TensorFlow 2.22, Linux) | 실행 확인. float 96.29%, int8 96.27%, C와 TFLite 불일치 0/10,000 |
| HLS 소스와 테스트벤치 (gcc) | 실행 확인, 20/20 PASS |
| main_mb.c (7세그 표시 포함) | 가짜(stub) 헤더로 문법만 확인 |
| Vitis HLS 합성, Vivado, Vitis, 보드 동작, UART 전송 | **확인하지 못함.** 문서의 절차를 따라 직접 확인 필요 |

`src/model_weights.h`, `src/test_vectors.h` 는 위 실행에서 만든 것이 들어 있어
02 문서를 건너뛰고 HLS부터 시작할 수도 있습니다. 다시 학습하면 값과 정확도는 조금 달라질 수 있습니다.

## 변경 내역
- main_mb.c: 인식 숫자를 7세그먼트에 표시
- vivado/basys3_sevenseg.xdc 추가
- 문서 02, 04, 05, 06, 07 보완 (Python 04·05 설명, gcc 설치, HLS 파일 구성, 7세그, XPAR 정의)
- environment.yml, docs/00_setup_windows.md 추가 (Anaconda + Xilinx 2022.2)
