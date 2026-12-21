# 01. AXI-Lite 사칙연산 IP (Vitis HLS 2022.2)

Basys3 + MicroBlaze 환경에서 가장 먼저 하기 좋은 HLS 예제입니다.  
정수 `a, b, op`를 AXI-Lite 레지스터로 받아 연산 결과를 반환합니다.

## 목표
- Vitis HLS의 `s_axilite` 인터페이스 사용법 익히기
- C Simulation / Synthesis / Export RTL 흐름 익히기
- Vivado에서 MicroBlaze와 연결 후 Vitis C 코드로 제어하기

## 기능
- `op=0`: `a + b`
- `op=1`: `a - b`
- `op=2`: `a * b`
- `op=3`: `acc += a` (누적기)
- `op=4`: `acc = 0` (누적기 클리어)

## 파일
- `hls/calc_accel.h` : 함수 선언
- `hls/calc_accel.cpp` : HLS 본체 (`#pragma HLS INTERFACE s_axilite`)
- `hls/tb_calc_accel.cpp` : C 시뮬레이션 테스트벤치
- `hls/run_hls.tcl` : HLS 실행 Tcl
- `vitis/main.c` : MicroBlaze에서 IP 레지스터 제어 예제

## 핵심 코드 설명

```cpp
void calc_accel(ap_int<32> a, ap_int<32> b, ap_uint<8> op,
                ap_int<32> *result, ap_int<32> *acc_out) {
#pragma HLS INTERFACE s_axilite port=return  bundle=CTRL
#pragma HLS INTERFACE s_axilite port=a       bundle=CTRL
#pragma HLS INTERFACE s_axilite port=b       bundle=CTRL
#pragma HLS INTERFACE s_axilite port=op      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=result  bundle=CTRL
#pragma HLS INTERFACE s_axilite port=acc_out bundle=CTRL

    static ap_int<32> acc = 0; // 합성 후에도 값 유지되는 내부 상태(레지스터)
#pragma HLS RESET variable=acc
    ...
}
```

- `s_axilite`: MicroBlaze가 메모리 맵 레지스터처럼 접근 가능
- `static acc`: 함수 호출 간 상태 유지 (누적기)
- `bundle=CTRL`: 제어 레지스터들을 하나의 AXI-Lite 인터페이스로 묶음

## 실행 방법 (Vitis HLS 2022.2)

### GUI
1. 프로젝트 생성 후 Top Function = `calc_accel`
2. `calc_accel.cpp` 추가, TB에 `tb_calc_accel.cpp` 추가
3. Part: `xc7a35tcpg236-1`, Clock: `10ns`
4. `C Simulation` 실행
5. `C Synthesis` 실행
6. `Export RTL` (IP Catalog)

### Tcl
```bat
vitis_hls -f run_hls.tcl
```

## Vivado 연동 (요약)
1. Basys3 MicroBlaze Block Design 생성
2. AXI GPIO(스위치/버튼/LED) + AXI UARTlite 추가
3. Export된 `calc_accel` IP를 IP Repository에 추가
4. Block Design에 추가 후 `Run Connection Automation`
5. Bitstream 생성, XSA Export

## Vitis 2022.2 펌웨어 포인트
- 생성된 `xcalc_accel_hw.h`에서 레지스터 오프셋 확인 (예제의 오프셋은 참고용)
- 스위치 값을 `a,b`로 매핑하고 버튼으로 `op` 선택
- `result`, `acc_out` 읽어서 UART 출력/7세그 표시

## Basys3 응용 아이디어
- SW[7:0]=a, SW[15:8]=b
- BTN으로 op 선택
- LED에 result 하위 16비트 표시
- 7세그먼트에 result 또는 acc 표시

## 주의사항
- `ap_int` 곱셈은 DSP를 사용할 수 있음 (자원 리포트 확인)
- 생성된 드라이버 헤더 이름/주소 매크로는 프로젝트명에 따라 달라짐
