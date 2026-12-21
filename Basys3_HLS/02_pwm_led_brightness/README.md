# 02. PWM/LED 밝기 제어 IP (Vitis HLS 2022.2)

소프트웨어가 설정한 `period`, `duty`, `enable` 값으로 LED PWM 출력을 만드는 예제입니다.

## 목표
- `s_axilite` + `ap_none` 출력 포트 조합 이해
- `ap_ctrl_none`으로 연속 동작형 IP 만들기
- 펌웨어에서 밝기 값을 바꿔 실시간 제어하기

## 동작 원리
- `cnt`가 `0 ~ period-1`까지 증가
- `cnt < duty` 구간이면 LED ON
- 나머지 구간은 OFF
- `enable=0`이면 출력 OFF 및 카운터 리셋

## 파일
- `hls/pwm_led.h/.cpp` : PWM HLS IP
- `hls/tb_pwm_led.cpp` : C 시뮬레이션 (반복 호출로 클럭 모사)
- `hls/run_hls.tcl` : HLS 빌드 스크립트
- `vitis/main.c` : duty를 점진적으로 변경하는 펌웨어 예제

## 핵심 코드 설명

```cpp
#pragma HLS INTERFACE ap_ctrl_none port=return
#pragma HLS INTERFACE s_axilite port=period      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=duty        bundle=CTRL
#pragma HLS INTERFACE s_axilite port=enable      bundle=CTRL
#pragma HLS INTERFACE ap_none   port=led_pwm
```

- `ap_ctrl_none`: start/done 핸드셰이크 없이 항상 실행되는 스타일
- `ap_none led_pwm`: AXI 레지스터가 아니라 실제 출력 핀으로 연결할 신호
- C 시뮬레이션에서는 `for` 루프로 함수를 여러 번 호출해 클럭 진행을 흉내냄

## Vivado 연결 포인트
- `led_pwm` 출력 포트를 외부로 make external 후 LED 핀 XDC에 연결
- 나머지 AXI-Lite는 MicroBlaze에 자동 연결
- 100MHz 클럭 사용 시 `period=1000`이면 PWM 주파수는 약 100kHz

## Vitis 제어 아이디어
- 버튼 UP/DOWN으로 duty 증감
- 스위치로 period 프리셋 변경
- UART로 현재 duty/period 출력

## 확장 과제
- LED 16개용 멀티채널 PWM으로 확장
- 숨쉬기(breathing) 효과를 펌웨어 또는 HLS 상태머신으로 구현
- `duty > period` 보호 로직 추가 (예제에 포함)
