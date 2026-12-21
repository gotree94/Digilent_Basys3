# Basys3 Vitis HLS 2022.2 예제 모음

Basys3(Artix-7 XC7A35T)에서 **Vitis HLS 2022.2**로 만들기 좋은 예제 5개를 정리한 프로젝트 패키지입니다.

> 중요: Basys3는 Zynq(PS+PL) 보드가 아니라 **MicroBlaze + PL(FPGA)** 중심 보드입니다.  
> 따라서 이 예제들은 `Vitis HLS(C/C++) -> RTL/IP Export -> Vivado(Block Design) -> Vitis(펌웨어)` 흐름을 기준으로 구성했습니다.

## 예제 목록

| No. | 예제 | 설명 | 권장 인터페이스/구성 | 난이도 |
|---:|---|---|---|---|
| 01 | [AXI-Lite 사칙연산 IP](./01_axi_lite_calc/README.md) | `a,b,op`를 받아 합/차/곱/누적 결과 반환. LED/7세그/UART 표시 | `s_axilite` + MicroBlaze | 하 |
| 02 | [PWM/LED 밝기 제어 IP](./02_pwm_led_brightness/README.md) | duty/period를 소프트웨어로 설정하여 LED 밝기 제어 | `s_axilite` + `ap_ctrl_none` + LED 출력 | 하~중 |
| 03 | [FIR 필터 IP](./03_fir_filter/README.md) | 샘플 스트림/배열에 FIR 필터 적용 (신호처리 가속) | `s_axilite`(입출력) 또는 `axis` 확장 | 중 |
| 04 | [소형 행렬곱/벡터 연산 IP](./04_matrix_vector_mul/README.md) | 4x4 행렬 × 4x1 벡터 연산 가속 | `s_axilite` + BRAM(bind_storage) | 중 |
| 05 | [이미지 처리 IP (64x64)](./05_image_processing_64x64/README.md) | 64x64 작은 영상에 Grayscale/Threshold/Sobel 처리 | BRAM 배열 + `s_axilite` (확장: `m_axi`/`axis`) | 중~상 |

## 공통 개발 흐름 (Vitis HLS 2022.2 기준)

1. **Vitis HLS 2022.2**에서 C/C++ 소스 + 테스트벤치 작성
2. `C Simulation`으로 기능 검증
3. `C Synthesis`로 RTL 합성
4. (선택) `C/RTL Co-Simulation`
5. `Export RTL` (Vivado IP 형태, `.zip`)
6. **Vivado 2022.2**에서 IP Repository에 추가 후 Block Design에 연결
7. Bitstream 생성 후 `.xsa` Export (bitstream 포함)
8. **Vitis 2022.2**에서 MicroBlaze용 플랫폼/애플리케이션 생성
9. 펌웨어에서 HLS IP 레지스터를 읽고/써서 결과를 LED/7세그/UART에 표시

## 폴더 구조

```text
Basys3_HLS/
├── README.md
├── docs/
│   └── Basys3_Vitis_HLS_Common_Guide.md
├── 01_axi_lite_calc/
│   ├── README.md
│   ├── hls/      (Vitis HLS 소스/테스트벤치/Tcl)
│   ├── vitis/    (MicroBlaze 제어용 C 코드)
│   └── vivado/   (연결 메모)
├── 02_pwm_led_brightness/
├── 03_fir_filter/
├── 04_matrix_vector_mul/
└── 05_image_processing_64x64/
```

## Basys3에서 HLS를 쓸 때 주의점
- **자원 제한**: Artix-7 XC7A35T는 BRAM/DSP/FF/LUT가 작아서 버퍼/배열 크기를 보수적으로 잡아야 합니다.
- **외부 DDR 없음(기본)**: 대용량 `m_axi` 버퍼보다 BRAM/소형 배열 예제가 적합합니다.
- **클럭**: Basys3 기본 100MHz를 기준으로 시작하는 것이 편합니다.
- **검증 순서**: C Simulation → Synthesis → (가능하면 Co-sim) → Vivado 통합 순서를 지키면 디버깅이 쉽습니다.

## 추천 학습 순서
1. `01_axi_lite_calc` (AXI-Lite 레지스터 제어 감각)
2. `02_pwm_led_brightness` (HLS IP의 실시간 출력 핀 제어)
3. `03_fir_filter` (DSP/배열/파이프라인 감각)
4. `04_matrix_vector_mul` (BRAM/루프 최적화)
5. `05_image_processing_64x64` (라인버퍼/영상처리 구조)

각 예제 폴더의 `README.md`에 상세한 구현 설명, 코드 해설, Vivado/Vitis 연동 절차, 확장 과제가 들어 있습니다.
