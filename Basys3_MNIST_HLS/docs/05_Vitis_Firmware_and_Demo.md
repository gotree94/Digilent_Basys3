# 05. Vitis 펌웨어와 데모

이 문서는 `vitis/src/main.c`의 동작과 보드 데모 방법을 설명합니다.

## 1. 펌웨어 역할

MicroBlaze 펌웨어는 추론 연산을 직접 하지 않습니다. 대신 다음을 수행합니다.

1. 입력 이미지(784B)를 BRAM에 기록
2. HLS IP에 start 명령
3. done 대기
4. 예측값/점수 읽기
5. UART 출력(및 7세그/LED 확장)

이 구조가 "소프트웨어가 전체 흐름을 제어하고, 하드웨어가 연산을 가속"하는 전형적인 방식입니다.

## 2. 주요 주소/매크로

```c
#define XPAR_MNIST_MLP_0_S_AXI_CTRL_BASEADDR 0x44A00000U
#define XPAR_AXI_BRAM_CTRL_IMG_BASEADDR      0xC0000000U
```

실제 값은 Vivado Address Editor → `xparameters.h`에서 확인해야 합니다.

HLS 레지스터 오프셋도 생성된 헤더를 확인하세요.

```c
#define XMNIST_CTRL_AP_CTRL   0x00
#define XMNIST_CTRL_PRED      0x10
#define XMNIST_CTRL_SCORES_0  0x20
```

Vitis HLS가 생성하는 드라이버(`xmnist_mlp_hw.h`)를 사용하면 더 안전합니다.

## 3. 이미지 쓰기

```c
static void bram_write_image(const uint8_t *img784) {
    for (int i = 0; i < IMG_BYTES; i++) {
        Xil_Out8((UINTPTR)(XPAR_AXI_BRAM_CTRL_IMG_BASEADDR + i), img784[i]);
    }
}
```

MNIST 이미지는 28×28=784바이트입니다. HLS IP의 `image[784]` BRAM과 같은 주소 공간에 기록되어야 합니다.

## 4. 추론 실행

```c
mnist_wr(XMNIST_CTRL_AP_CTRL, AP_START);
while ((mnist_rd(XMNIST_CTRL_AP_CTRL) & AP_DONE) == 0) {}
```

- `AP_START` 비트로 연산 시작
- `AP_DONE` 비트가 set될 때까지 폴링

인터럽트 방식으로 바꾸면 CPU 효율이 올라갑니다.

## 5. 결과 읽기

```c
pred = (int32_t)mnist_rd(XMNIST_CTRL_PRED);
for (int i = 0; i < 10; i++) {
    scores[i] = (int32_t)mnist_rd(XMNIST_CTRL_SCORES_0 + i * 4);
}
```

`pred`는 0~9 숫자입니다. `scores`는 softmax 전 logits이므로 직접 확률로 해석하면 안 됩니다. 필요하면 펌웨어에서 softmax를 계산할 수 있습니다.

## 6. UART 출력 예시

```text
=== Basys3 MNIST HLS Demo ===
[MNIST] pred=7 cycles=25631
scores: -120 45 -30 ... 920 ...
```

## 7. 보드 데모 절차

1. Vivado bitstream + XSA 준비
2. Vitis Platform/Application 생성
3. `vitis/src/main.c` 복사 후 주소/오프셋 수정
4. Build
5. Basys3 연결 → Program FPGA → Run
6. UART 터미널(9600 8N1)에서 로그 확인

## 8. 실제 이미지 입력 방법

현재 템플릿은 placeholder 이미지(`sample_digit_0_like`)를 사용합니다. 실제 데모를 위해 다음 중 하나를 선택합니다.

### 방법 A: UART로 이미지 전송 (권장)
1. PC에서 784바이트 전송 스크립트 작성
2. MicroBlaze가 UART RX로 784바이트 수신
3. BRAM에 기록 후 추론 실행

Python 전송 예(개념):
```python
import serial
img = ...  # 784 bytes
ser.write(bytes(img))
```

### 방법 B: 헤더에 여러 테스트 샘플 내장
`hls/tb/test_samples.h`의 샘플을 펌웨어에도 복사해 버튼으로 샘플을 전환합니다. 가장 간단합니다.

### 방법 C: 스위치로 샘플 선택
SW[2:0]로 0~7 샘플을 선택하고 BTNU로 추론 시작합니다.

## 9. 7세그먼트 출력 확장

이미 `Basys3_Vitis` 프로젝트의 AXI 7세그먼트 IP를 재사용할 수 있습니다.

- `pred` 값을 7세그먼트에 표시
- `scores` 최댓값을 HEX로 표시
- 추론 중/완료 상태를 LED로 표시

## 10. 타이머/성능 측정

AXI Timer를 추가하면 다음을 측정할 수 있습니다.

- 단일 추론 사이클 수
- 클럭 100MHz 기준 추론 시간 = cycles × 10ns
- 루프 언roll 전후 성능 비교

예: 25,000 cycles → 약 250us

## 11. 인터럽트 기반 개선

폴링 대신 다음 구조로 개선할 수 있습니다.

1. HLS IP `ap_done`을 AXI Interrupt Controller에 연결
2. MicroBlaze 인터럽트 핸들러에서 결과 읽기
3. 메인 루프는 UART/UI 처리에 집중

## 12. 확장 과제

| 과제 | 난이도 | 내용 |
|---|---|---|
| 여러 샘플 버튼 전환 | 하 | 5개 내장 샘플을 BTN으로 선택 |
| UART 이미지 수신 | 중 | 784바이트 프로토콜 구현 |
| Softmax 출력 | 하 | logits → 확률 변환 |
| 7세그 결과 표시 | 하 | pred 숫자 표시 |
| INT16 모델 | 중 | 정확도 ↑, 자원 ↑ |
| CNN 소형화 | 상 | conv/pool 라인버퍼 설계 |
| 스트리밍 입력 | 상 | AXI-Stream + FIFO |

## 13. 체크리스트

- [ ] `xparameters.h` 주소 확인
- [ ] `xmnist_mlp_hw.h` 레지스터 오프셋 확인
- [ ] BRAM에 784바이트 정상 기록 확인
- [ ] AP_DONE 폴링 정상 동작 확인
- [ ] UART로 pred 출력 확인
- [ ] C Simulation 결과와 보드 결과 일치 확인
