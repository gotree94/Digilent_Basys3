# main_mb.c

## 역할
Basys3 MicroBlaze 환경에서 동작하는 **보드용 메인 프로그램**이다. UART로 MNIST 이미지를 수신하고, SW(또는 SW+HW IP) 추론을 수행한 뒤 결과를 UART/LED/7-segment로 출력한다.

## 주요 구성

### 빌드 옵션
```c
#define USE_HW_IP 0
```
- `0`: 소프트웨어 추론(`mnist_core`)만 실행
- `1`: 소프트웨어 추론 + HLS IP(`xmnist_ip`) 실행 후 결과/사이클 비교

### 의존 헤더/드라이버
- Xilinx BSP: `xparameters.h`, `xil_printf.h`, `xil_io.h`
- 주변장치 드라이버: UARTLite, GPIO, TmrCtr
- 추론 코어: `mnist_core.h`
- HW IP 사용 시: `xmnist_ip.h`

### 하드웨어 주소/장치
- 7-seg (AXI): `SEG_BASE` (`XPAR_AXI_SEVENSEG_0_BASEADDR`, 없으면 `0x44A00000`)
  - `SEG_DATA(0x0)`: 표시 값(하위 4비트 숫자)
  - `SEG_CTRL(0x4)`: digit enable 등 제어
- UARTLite: `XPAR_UARTLITE_0_BASEADDR`
- GPIO(LED), TimerCtr: XPAR 정의 사용

## 함수별 상세

### `show_digit(int d)`
- 7-seg에 숫자 1자리(`d & 0xF`) 표시.
- `DATA`에 값 쓰고 `CTRL=0x01`로 표시 활성화.

### `rx()`
- UARTLite에서 바이트 1개를 블로킹 수신 (`XUartLite_RecvByte`).

### `recv_image()`
- 동기 헤더 `0xAA 0x55`를 받을 때까지 대기.
- 이후 784바이트 payload 수신.
- 각 바이트를 `int8_t((int)rx() - 128)`로 변환해 `img[]`에 저장.
  - 입력을 signed int8 도메인(대략 -128..127)으로 맞춤.

### `timer_start()` / `timer_stop()`
- AXI Timer Counter 0번 카운터를 리셋/시작/정지.
- `timer_stop()`은 정지 후 카운터 값을 사이클 수로 반환.

## `main()` 동작 흐름

### 1) 초기화
- LED GPIO 초기화 및 출력 설정
- 타이머 초기화
- `USE_HW_IP==1`이면 `XMnist_ip_Initialize()` 수행 (실패 시 에러 출력)
- 7-seg 표시 끔 (`CTRL=0x00`)
- `MNIST ready` 출력

### 2) 메인 루프 (무한)
1. `recv_image()`로 이미지 1장 수신
2. SW 추론 시간 측정
   - `timer_start()`
   - `mnist_infer(img, scores)`
   - `sw = mnist_argmax(scores)`
   - `sw_cyc = timer_stop()`
3. 결과 출력/표시
   - `USE_HW_IP==0`: LED에 one-hot(`1u << sw`) 표시, 7-seg에 `sw` 표시, UART로 `sw`, `sw_cyc` 출력
   - `USE_HW_IP==1`:
     - HW IP에 이미지 write (`XMnist_ip_Write_img_Bytes`)
     - `Start` 후 `IsDone` 폴링 대기
     - 반환 예측값(`Get_return`)과 점수(`Read_scores_Bytes`) 읽기
     - HW/SW 점수 배열 원소 비교(`same`)
     - HW 결과를 LED/7-seg에 표시
     - `sw/hw/match/sw_cyc/hw_cyc` UART 출력

## 프로토콜/인터페이스 요약
- UART 입력 프레임: `[0xAA][0x55][784 bytes payload]`
- UART 출력:
  - SW 전용: `sw=%d sw_cyc=%d`
  - SW+HW: `sw=%d hw=%d match=%d sw_cyc=%d hw_cyc=%d`
- LED: 예측 숫자 위치 비트 on (one-hot)

## 참고 사항
- `USE_HW_IP==1`의 `hw_cyc` 측정은 이미지 write + IP 실행 + 완료 대기까지 포함하므로 순수 연산 시간보다 크게 측정될 수 있다(주석에도 명시).
- `show_digit()`는 1자리 표시용이므로 0~9 표시에 적합하다.
- 루프는 종료 조건이 없는 펌웨어 형태다.
