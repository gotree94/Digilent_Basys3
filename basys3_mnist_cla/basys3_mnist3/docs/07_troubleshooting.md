# 07. 문제 해결

| 증상 | 확인 |
|---|---|
| 04_verify 에서 gcc 를 찾을 수 없음 | gcc 설치와 PATH |
| HLS 에서 헤더를 못 찾음 | 모든 소스가 src 한 폴더에 있는지, test_vectors.h 를 TestBench 에 추가했는지 |
| Vivado IP 목록에 mnist_ip 없음 | Export RTL 했는지, Repository 경로, Report IP Status |
| 플랫폼 빌드 중 HLS IP 드라이버 Makefile 오류(`*.o` 관련) | XSA/플랫폼의 `drivers/mnist_ip*/src/Makefile` 에서 `*.c`, `*.o` 지정을 `$(wildcard *.c)` 방식으로 수정 후 재빌드 |
| `region lmb_bram overflowed` | 로컬 메모리 64KB 인지, -O2, HW 만 쓸 때는 SW 추론 제거 |
| 터미널에 아무것도 안 나옴 | COM 번호, 115200, 리셋 극성, XDC 의 TX/RX |
| 05 가 "응답 없음" | 다른 터미널이 포트를 점유, 프로그램 실행 여부, BTNC 로 리셋 |
| 글자가 깨짐 | Uartlite baud 가 115200 인지 (바꾸면 비트스트림 재생성) |
| 05 는 되는데 match=0 | C/RTL cosim 재확인, IP 를 다시 만들었으면 Vivado 에서 Upgrade IP → 비트스트림 → XSA → Vitis 의 Update Hardware Specification |
| 모델을 다시 학습함 | 03 → 04 → HLS 합성/Export → Upgrade IP → 비트스트림 → XSA 순서로 모두 갱신 |

## 다음 확장 과제
1. HLS UNROLL / ARRAY_PARTITION 으로 지연시간과 자원 비교
2. 작은 CNN 으로 교체 (conv, pooling 함수 추가. 검증 순서는 동일)
3. 7세그 IP 연동, 인식 점수 표시

## 진행 중 확인된 오류
| 오류 | 원인과 해결 |
|---|---|
| `FileNotFoundError: [WinError 2]` (04) | gcc 없음. 02_python.md 6절 |
| `pacman` 을 찾을 수 없음 | Anaconda Prompt 가 아닌 MSYS2 UCRT64 창에서 실행 |
| HLS `clang compile failed`, `obj/main_mb.o` 없음 | HLS 프로젝트에서 main_mb.c 제거 |
| `xparameters.h` 등 미정의 | 06_vitis.md 의 XSA/플랫폼 빌드 순서 |

`oneDNN custom operations are on` 은 안내 메시지이며 오류가 아닙니다.
