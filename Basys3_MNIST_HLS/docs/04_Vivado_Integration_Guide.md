# 04. Vivado 2022.2 통합 가이드

이 문서는 Vitis HLS에서 export한 `mnist_mlp` IP를 Basys3 MicroBlaze 시스템에 연결하는 절차를 설명합니다.

## 1. 사전 준비물

- Vivado 2022.2
- Basys3 보드 파일 설치
- HLS export 결과: `hls/ip_export.zip` 또는 `hls/ip_export/`
- 이 프로젝트의 `hls/src/weights_int8.h`가 포함된 상태로 합성된 IP

## 2. Vivado 프로젝트 생성

1. Vivado 실행 → `Create Project`
2. 이름 예: `basys3_mnist_hls`
3. Project Type: `RTL Project`
4. Board: **Basys3** 선택
5. Finish

## 3. Block Design 생성

1. `Create Block Design`, 이름 `system`
2. `MicroBlaze` IP 추가
3. `Run Block Automation`
   - Preset: Microcontroller 권장
   - Local Memory: 64KB 이상 권장
   - Debug: MDM 활성화

## 4. 클럭/리셋

1. `Clocking Wizard` 추가
   - 입력: Basys3 100MHz sys_clock
   - 출력: `clk_out1 = 100MHz`
2. `Processor System Reset` 추가
   - `slowest_sync_clk` = 100MHz
   - `ext_reset_in` = 보드 리셋(BTNC 등)
   - `locked` = Clocking Wizard locked

## 5. AXI 주변장치 추가

다음 IP를 추가하고 `Run Connection Automation`을 수행합니다.

| IP | 용도 |
|---|---|
| AXI Uartlite | PC 터미널 로그 |
| AXI GPIO | LED/7세그/버튼 |
| AXI BRAM Controller | HLS IP의 image 버퍼 접근 |
| AXI Timer | 추론 사이클 측정(선택) |

### 5-1. BRAM 구성 예시
- AXI BRAM Controller를 1개 추가
- BRAM(Block RAM Generator)을 1개 추가
- BRAM 포트를 AXI BRAM Controller와 HLS IP `image` 포트에 연결

주의: HLS IP의 `image`가 BRAM 인터페이스로 합성되어야 이 연결이 가능합니다.

### 5-2. GPIO 구성 예시
- LED용: 16-bit output
- 버튼용: 5-bit input
- (선택) 스위치용: 16-bit input

## 6. HLS IP 추가

### 6-1. IP Repository 등록
1. `Tools → Settings → IP → Repository`
2. `+` 클릭
3. `C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\hls\ip_export` 추가
4. `mnist_mlp` IP가 인식되는지 확인

### 6-2. Block Design에 추가
1. `mnist_mlp` 검색 후 배치
2. `Run Connection Automation`
   - `s_axi_CTRL` → MicroBlaze AXI
   - `aclk` → 100MHz
   - `aresetn` → proc_sys_reset
3. `image` 포트는 위에서 만든 BRAM에 연결

### 6-3. 외부 포트
`led`, `btn`, `sw`, `uart` 등은 보드 인터페이스 자동 연결을 사용하면 편합니다.

## 7. Address Editor 확인

Vitis에서 사용할 주소를 기록합니다.

예시:
| peripheral | base address |
|---|---|
| mnist_mlp s_axi_CTRL | 0x44A0_0000 |
| AXI BRAM Controller | 0xC000_0000 |
| AXI Timer | 0x41C0_0000 |

이 값은 `xparameters.h`에서 다시 확인합니다.

## 8. 제약(XDC)

Basys3 보드 인터페이스를 사용하면 대부분 자동 할당됩니다. 수동으로 할당해야 한다면 Digilent Basys3 Master XDC를 참고합니다.

예시(LED/버튼/BTN reset):
```tcl
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
```

이 템플릿의 핵심은 HLS IP ↔ BRAM ↔ MicroBlaze 연결이므로, XDC는 프로젝트 스타일에 맞게 조정하면 됩니다.

## 9. 검증/빌드

1. `Validate Design`
2. HDL Wrapper 생성
3. `Generate Bitstream`
4. `Export Hardware` → **Include bitstream** 체크
5. `.xsa` 저장

## 10. 자주 발생하는 문제

### 10-1. `image` 포트가 안 보임
HLS 합성 시 `bram` 인터페이스가 적용되었는지 확인합니다. `BIND_STORAGE`와 `INTERFACE bram` 프라그마를 확인하세요.

### 10-2. BRAM 데이터가 안 읽힘
- AXI BRAM Controller 주소가 Vitis 코드의 `XPAR_AXI_BRAM_CTRL_IMG_BASEADDR`와 일치하는지 확인
- BRAM width/depth가 최소 784바이트(권장 1024 or 2048 bytes)인지 확인

### 10-3. HLS IP가 done을 안 올림
- `ap_start`가 실제로 기록되었는지 ILA 또는 레지스터 리드백으로 확인
- `s_axilite` 클럭/리셋이 올바르게 연결되었는지 확인

### 10-4. 타이밍 실패
Layer1 루프를 완전 언롤한 경우 자원/타이밍이 급증할 수 있습니다. 기본 템플릿은 시간 분할 구조이므로 가능한 한 기본 상태에서 먼저 성공시키세요.

## 11. 다음 단계

XSA가 준비되면 `docs/05_Vitis_Firmware_and_Demo.md`로 넘어가 펌웨어를 빌드합니다.
