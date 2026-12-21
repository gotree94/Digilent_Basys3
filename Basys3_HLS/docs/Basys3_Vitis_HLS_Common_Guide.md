# Basys3 Vitis HLS 2022.2 공통 가이드

이 문서는 `Basys3_HLS`의 5개 예제를 공통으로 진행할 때 필요한 기준 절차를 정리합니다.

## 1. 권장 개발 환경
- Board: Digilent Basys3 (XC7A35T-1CPG236C)
- Vitis HLS: 2022.2
- Vivado: 2022.2
- Vitis: 2022.2 (MicroBlaze 펌웨어)
- UART 터미널: 9600 8N1

## 2. 공통 아키텍처 (권장)

```text
[PC/Vitis HLS 2022.2] C/C++ 알고리즘
          |
          | C sim / C synth / Export RTL (IP)
          v
[Vivado 2022.2] MicroBlaze + AXI Interconnect + HLS IP + GPIO/UART/7Seg
          |
          | Bitstream + XSA export
          v
[Vitis 2022.2] MicroBlaze firmware
          |
          +--> HLS IP 제어 (AXI-Lite)
          +--> LED/7-Seg/UART 출력
```

## 3. Vitis HLS 프로젝트 생성 (GUI)
1. Vitis HLS 2022.2 실행
2. `Create Project`
3. Top Function 지정 (예: `calc_accel`)
4. `Add Files`에 `hls/*.cpp` 추가
5. `Add Test Bench`에 `hls/tb_*.cpp` 추가
6. Part 선택: `xc7a35tcpg236-1` (또는 Basys3 보드)
7. Clock period: `10ns` (100MHz)

### 실행 순서
- `Run C Simulation`
- `Run C Synthesis`
- `Run C/RTL Cosimulation` (선택, 가능하면 수행)
- `Export RTL` (format: Vivado IP)

## 4. Vitis HLS Tcl 실행 (빠른 방법)
각 예제의 `hls/run_hls.tcl`을 사용하면 동일한 흐름을 재현하기 쉽습니다.

Vitis HLS Command Prompt 예시:
```tcl
vitis_hls -f run_hls.tcl
```

> Tcl의 `add_files`, `set_top`, `part`는 환경에 맞게 조정 가능합니다.

## 5. Vivado 연동 (공통)
1. Vivado 프로젝트 생성 (Basys3)
2. `Settings -> IP -> Repository`에 HLS export 경로 추가
3. Block Design 생성
4. MicroBlaze 기본 시스템 구성 (Clocking Wizard + AXI Interconnect + Local Memory)
5. AXI GPIO / AXI UARTlite 추가
6. HLS IP 추가 후 `Run Connection Automation`
7. 필요한 외부 포트(LED/PWM 등) 연결
8. `Validate Design` -> `Create HDL Wrapper` -> `Generate Bitstream`
9. `Export Hardware (Include bitstream)`로 XSA 생성

## 6. Vitis (펌웨어) 연동 (공통)
1. XSA로 Platform 생성
2. Application 생성 (Empty Application / Hello World)
3. 예제의 `vitis/main.c`를 참고해 소스 작성
4. `xparameters.h`에서 HLS IP base address / GPIO device ID 확인
5. Build 후 Run/Debug

## 7. 인터페이스 선택 가이드

### `s_axilite` (권장 시작점)
- MicroBlaze에서 레지스터 읽기/쓰기 쉬움
- 제어형 IP(파라미터 설정, 상태 읽기)에 적합
- Basys3 입문용으로 가장 편함

### `ap_none` / 출력 포트
- PWM처럼 연속 출력 신호가 필요할 때 사용
- `ap_ctrl_none`과 함께 사용하면 항상 동작하는 하드웨어 블록 구현 가능

### BRAM (`bind_storage`, 배열 인터페이스)
- 소형 버퍼/행렬/이미지 저장에 적합
- Basys3처럼 DDR이 없는 환경에서 유용

### `axis` / `m_axi` (확장)
- 스트리밍/대용량 전송에 유용
- Basys3에서는 DMA/메모리 구조를 함께 설계해야 하므로 난이도 상승

## 8. 디버깅 팁
- HLS C simulation 결과가 틀리면 RTL 합성으로 넘어가지 말 것
- `ap_ctrl_hs`/`ap_ctrl_none` 혼동 주의 (PWM/연속동작 IP에서 중요)
- Vitis에서 주소 매크로 이름이 다를 수 있으므로 `xparameters.h`를 항상 확인
- 100MHz 기준으로 먼저 성공 후, 클럭/최적화는 나중에 조정
- 큰 배열은 `#pragma HLS BIND_STORAGE`로 BRAM/LUTRAM 의도를 명시

## 9. 이 패키지의 범위
- 각 예제는 **교육용 소스 템플릿 + 상세 설명**을 제공합니다.
- 실제 Vivado/Vitis 프로젝트 파일(.xpr/.xsa)은 환경에 따라 다르므로, 본 패키지는 **재현 절차와 핵심 소스** 중심으로 정리했습니다.
