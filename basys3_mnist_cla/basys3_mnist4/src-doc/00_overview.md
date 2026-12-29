# basys3_mnist3/src 코드 구성 개요

## 목적
Basys3 + MicroBlaze 환경에서 MNIST(손글씨 숫자) 분류를 수행하기 위한 **int8 양자화 추론 코드** 모음이다. 같은 추론 코어(`mnist_core`)를 PC 검증, HLS IP 합성, MicroBlaze 실보드 실행에서 재사용하는 구조다.

## 파일 역할 요약

| 파일 | 역할 | 사용 대상 |
|---|---|---|
| `mnist_core.h` | 추론 코어 API/상수 선언 (`N_IN/N_HID/N_OUT`, `mnist_infer`, `mnist_argmax`) | 공통 |
| `mnist_core.c` | 2층 MLP int8 추론 구현 (양자화/재양자화/ReLU/argmax) | PC, HLS, MicroBlaze |
| `mnist_ip.h` | HLS 최상위 IP 함수 선언 | HLS/Vitis HLS |
| `mnist_ip.c` | HLS 최상위 래퍼. AXI-Lite 인터페이스 지시문 포함, `mnist_infer` 호출 후 점수 복사/예측 반환 | HLS/Vitis HLS |
| `model_weights.h` | 학습된 int8 가중치/바이어스/양자화 파라미터(자동 생성물) | 코어 컴파일 시 포함 |
| `tb_mnist_ip.c` | HLS/시뮬레이션용 테스트벤치. 테스트 벡터로 `mnist_ip` 검증 | HLS C-sim/Co-sim, PC 테스트 |
| `test_vectors.h` | 테스트 입력/기대 출력/정답 라벨(자동 생성물) | 테스트벤치 |
| `main_pc.c` | PC용 배치 추론 프로그램. 바이너리 입력을 읽어 추론 결과를 바이너리로 저장 | PC |
| `main_mb.c` | MicroBlaze용 메인. UART로 이미지 수신, SW/HW 추론, 타이머 측정, LED/7-seg 표시 | Basys3(MicroBlaze) |

## 전체 데이터 흐름

```text
[학습/내보내기 스크립트]
    -> model_weights.h (가중치/양자화 파라미터)
    -> test_vectors.h  (테스트 벡터)

[공통 추론 코어]
mnist_core.h/c + model_weights.h
    - 입력: int8[784] (28x28, zero-point 보정 포함)
    - 출력: int8[10] (클래스 점수/logit 유사값)
    - 예측: argmax

          +----------------------+
          |                      |
      [HLS 경로]             [소프트웨어 경로]
mnist_ip.c/h              main_pc.c / main_mb.c
(AXI-Lite top)            (직접 mnist_core 호출)
    |                          |
Vitis HLS IP 합성          PC 파일 I/O 또는
    |                      Basys3 UART/LED/7-seg
Vivado/Vitis에서 HW 연결
```

## 모델/양자화 구조
- 네트워크: `784 -> 32 -> 10` 완전연결(MLP) 2층
- 입력/은닉/출력 텐서: `int8`
- 누적(accumulator): `int32` (`int64` 중간 곱 포함)
- 1층: `acc = B1 + Σ (in - IN1_ZP) * W1`, 재양자화 후 `+ OUT1_ZP`, ReLU(`max(OUT1_ZP, x)`) 적용
- 2층: `acc = B2 + Σ (hid - IN2_ZP) * W2`, 재양자화 후 `+ OUT2_ZP`, clamp만 적용(로짓)
- 재양자화: `round(acc * mult / 2^(31-shift))` (`requant`)

`model_weights.h`의 주요 파라미터:
- `IN1_ZP=-128`, `OUT1_ZP=-128`, `IN2_ZP=-128`, `OUT2_ZP=24`
- `W1[25088]`, `B1[32]`, `M1[32]`, `S1[32]`
- `W2[320]`, `B2[10]`, `M2[10]`, `S2[10]`

## 실행/검증 관점
- **HLS 검증**: `tb_mnist_ip.c`가 `test_vectors.h`의 20개 벡터에 대해 점수 일치/정답 일치 확인 (`PASS/FAIL`).
- **PC 검증**: `main_pc.c`가 `in.bin`(784바이트 단위) -> `out.bin`(10바이트 단위) 변환.
- **보드 실행**: `main_mb.c`가 UART 프레임(`AA 55` + 784 bytes)을 수신해 추론. `USE_HW_IP`로 SW-only 또는 SW/HW 비교 모드 선택.

## 빌드 시 주의점
- `mnist_core.c`는 `model_weights.h`를 포함하므로 같은 추론 파라미터를 사용하려면 함께 컴파일되어야 한다.
- `tb_mnist_ip.c`는 `test_vectors.h`가 필요하다.
- `main_mb.c`는 Xilinx BSP/드라이버(`xparameters.h`, UARTLite, GPIO, TmrCtr, 선택적으로 `xmnist_ip`)에 의존한다.
- `mnist_ip.c`의 `#pragma HLS INTERFACE s_axilite`는 Vitis HLS 합성용이며 일반 C 컴파일러에서는 무시되거나 환경에 따라 경고가 날 수 있다.
- 소스 주석은 인코딩이 깨져 보이는 부분이 있으나(터미널 출력 기준), 코드 동작 자체는 명확하다.
