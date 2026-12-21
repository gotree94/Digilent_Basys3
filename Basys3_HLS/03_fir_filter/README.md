# 03. FIR 필터 IP (Vitis HLS 2022.2)

센서/오디오 샘플(정수) 스트림에 FIR 필터를 적용하는 예제입니다. Basys3에서는 소형 탭 수(예: 11탭)로 시작하는 것이 적합합니다.

## 목표
- 시프트 레지스터 + MAC 구조를 HLS로 구현
- 배열 파티셔닝/언롤링의 효과 이해
- MicroBlaze가 샘플을 쓰고 필터 결과를 읽는 구조 구현

## 파일
- `hls/fir_filter.h/.cpp` : 11탭 FIR 필터
- `hls/tb_fir_filter.cpp` : 임펄스 응답 테스트
- `hls/run_hls.tcl` : HLS 실행 Tcl
- `vitis/main.c` : 샘플 입력/출력 예제

## 핵심 코드 설명

```cpp
static data_t shift_reg[N_TAPS];
#pragma HLS ARRAY_PARTITION variable=shift_reg complete dim=1

for (int i = N_TAPS - 1; i > 0; i--) {
#pragma HLS UNROLL
    shift_reg[i] = shift_reg[i - 1];
}
shift_reg[0] = sample_in;

acc_t acc = 0;
for (int i = 0; i < N_TAPS; i++) {
#pragma HLS UNROLL
    acc += (acc_t)shift_reg[i] * (acc_t)taps[i];
}
```

- `UNROLL`: 탭 수가 작을 때 조합/병렬 MAC 구조를 만들기 쉬움
- `ARRAY_PARTITION complete`: 시프트 레지스터/계수 배열을 동시에 접근 가능
- `acc_t`를 넓게 잡아 곱셈 누적 오버플로 방지

## 인터페이스 선택
이 예제는 교육용으로 **샘플 1개당 함수 1회 호출** 구조(AXI-Lite 친화적)입니다.
실제 스트리밍 가속은 `AXI4-Stream`(`axis`) 버전으로 확장하는 것이 좋습니다.

## Vivado/Vitis 연동 포인트
- 펌웨어가 샘플을 레지스터에 쓰고 결과를 읽음
- UART로 입력/출력 값을 찍어 필터 효과 확인
- 샘플 공급 속도는 타이머 인터럽트로 일정하게 만들면 더 좋음

## 성능/자원 팁 (Basys3)
- 탭 수를 늘리면 DSP/LUT 사용량 증가
- 먼저 11탭/16탭처럼 작게 시작
- 고정소수점(`ap_fixed`) 버전으로 확장 가능

## 확장 과제
- `axis` 입력/출력으로 바꿔 DMA/스트림 구조 실습
- 계수값을 AXI-Lite로 런타임 변경 가능하게 변경
- 저역통과/고역통과 계수 세트 비교
