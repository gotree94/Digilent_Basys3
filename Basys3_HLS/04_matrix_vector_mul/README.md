# 04. 소형 행렬곱/벡터 연산 IP (Vitis HLS 2022.2)

`4x4 행렬 A`와 `4x1 벡터 b`를 곱해 `c = A*b`를 계산하는 HLS IP 예제입니다.

## 목표
- 소형 선형대수 연산을 HLS로 구현
- BRAM 바인딩(`BIND_STORAGE`) 사용법 익히기
- 루프 언롤/배열 파티션 기본 감각 익히기

## 파일
- `hls/matvec4x4.h/.cpp` : HLS 커널
- `hls/tb_matvec4x4.cpp` : C 시뮬레이션 테스트
- `hls/run_hls.tcl` : HLS 실행 Tcl
- `vitis/main.c` : MicroBlaze 제어 예제

## 핵심 코드 설명

```cpp
void matvec4x4(data_t a[N * N], data_t b[N], data_t c[N]) {
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=a      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=b      bundle=CTRL
#pragma HLS INTERFACE s_axilite port=c      bundle=CTRL
#pragma HLS BIND_STORAGE variable=a type=ram_1p impl=bram
```

- `a,b,c`를 AXI-Lite로 접근 가능하게 노출 (작은 크기라 교육용으로 적합)
- `a`를 BRAM으로 명시 바인딩해 저장소 의도를 분명히 함
- `b_local`을 complete partition하여 반복 접근 비용을 줄임

## Basys3 관점
- 4x4는 매우 작아서 자원 부담이 적음
- 더 큰 행렬(예: 32x32)로 확장 시 AXI-Lite는 비효율적이므로 `m_axi`/스트림/버퍼 구조를 고려해야 함

## 실행/검증
1. `tb_matvec4x4.cpp`로 C Simulation
2. Synthesis 후 DSP/BRAM/LUT 사용량 확인
3. Export RTL 후 Vivado에서 MicroBlaze와 연결
4. Vitis에서 A,b를 쓰고 c를 읽어 UART 출력

## 확장 과제
- 4x4 행렬곱( C = A x B )으로 확장
- `ap_fixed` 사용해 고정소수점 연산 실습
- 블록 행렬곱 구조로 확장하며 BRAM 분할 실습
