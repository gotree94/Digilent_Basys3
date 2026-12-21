# Vivado 2022.2 + Vitis 2022.2 제작 가이드 (Basys3 MicroBlaze)

이 문서는 `Basys3_Vitis` 프로젝트를 **처음부터 따라 만들어서** Basys3에서 펌웨어로 주변장치를 제어하는 방법을 설명합니다.

- 대상 보드: Digilent Basys3
- 툴: Vivado 2022.2, Vitis 2022.2
- 목표: MicroBlaze + AXI GPIO/UART + 커스텀 7세그먼트 AXI IP + 펌웨어 제어

---

## 0. 완성 결과물 개요

### 하드웨어 (Vivado)
- MicroBlaze 소프트 프로세서
- AXI GPIO 1개: LED 16비트 출력
- AXI GPIO 1개: 스위치 16비트 입력 + 버튼 5비트 입력 (Dual channel)
- AXI Uartlite: USB-UART 디버그 출력
- 커스텀 AXI4-Lite IP: 7세그먼트 표시 제어 (`axi_sevenseg_1.0`)
  - 내부에서 `seven_segment_decoder.v` 재사용 (Basys3_advanc에서 가져온 코드)

### 소프트웨어 (Vitis)
- `main.c`가 주기적으로 스위치/버튼을 읽고
- 모드를 판단하여
- LED와 7세그먼트 출력값을 갱신

---

## 1. 사전 준비

### 1-1. 설치/환경
- Vivado 2022.2 설치
- Vitis 2022.2 설치
- Basys3 보드 파일(보드 파트) 설치 (Vivado Board Store)

### 1-2. 준비 파일 (이 폴더)
- `hw/ip_repo/axi_sevenseg_1.0/hdl/` (커스텀 AXI 7세그 IP)
- `hw/constr/basys3_microblaze.xdc` (7세그먼트 핀 제약)
- `sw/app/src/main.c` (펌웨어)

---

## 2. Vivado 프로젝트 생성 (하드웨어)

## 2-1. 새 프로젝트 생성
1. Vivado 2022.2 실행
2. `Create Project`
3. 프로젝트 이름 예: `basys3_microblaze_vitis`
4. Project Type: **RTL Project**
5. `Do not specify sources at this time` 체크 가능
6. Board 선택: **Basys3**
7. Finish

## 2-2. Block Design 생성
1. `Create Block Design`
2. 이름 예: `system`

---

## 3. MicroBlaze 기본 시스템 구성

## 3-1. MicroBlaze 추가
1. Block Design에 `MicroBlaze` IP 추가
2. `Run Block Automation` 클릭
3. 권장 설정(초보자용):
   - Preset: **Microcontroller** (또는 기본값)
   - Local memory: 32KB 이상 (가능하면 64KB)
   - Debug module 활성화 (MDM)
4. Apply/OK

이 단계에서 보통 다음이 자동 생성됩니다.
- MicroBlaze
- Local memory (DLMB/ILMB + BRAM)
- MDM
- Reset 관련 블록 일부

## 3-2. Clocking Wizard 추가 (보드 클럭 정리)
1. `Clocking Wizard` 추가
2. `Run Connection Automation` 또는 수동 설정
3. Basys3 `sys_clock`(100MHz) 입력 사용
4. 출력 클럭: `clk_out1 = 100.000 MHz` (간단하게 100MHz 사용)

> Basys3 보드 자동화가 이미 clock/reset을 구성하는 경우 중복되지 않게 확인하세요.

## 3-3. Processor System Reset 확인
- `proc_sys_reset`가 Clocking Wizard의 `locked`와 외부 reset에 연결되도록 구성
- `slowest_sync_clk`는 100MHz에 연결

---

## 4. AXI 주변장치 추가 (보드 자동화 활용)

## 4-1. AXI Uartlite 추가
1. `AXI Uartlite` 추가
2. `Run Connection Automation` 실행
3. `usb_uart` 인터페이스를 Basys3 보드 UART에 연결 (자동 선택되는 경우 선택)
4. Baud rate는 9600 (기본값 사용 가능)

## 4-2. AXI GPIO (LED) 추가
1. `AXI GPIO` 추가 (이름을 `axi_gpio_leds`로 변경 권장)
2. `Run Connection Automation`
3. `led_16bits` 보드 인터페이스로 연결
4. 설정 확인
   - GPIO width: 16
   - All Outputs

## 4-3. AXI GPIO (Switches + Buttons) 추가
1. `AXI GPIO` 추가 (이름을 `axi_gpio_input`으로 변경 권장)
2. Block Properties에서 **Enable Dual Channel** 체크
3. `Run Connection Automation`
4. 채널 연결
   - GPIO (CH1): `dip_switches_16bits`
   - GPIO2 (CH2): `push_buttons_5bits`
5. 설정 확인
   - CH1: 16-bit input
   - CH2: 5-bit input

## 4-4. AXI Interconnect/주소 자동 연결
- `Run Connection Automation`을 모두 수행하면 AXI Interconnect와 주소가 자동 할당됨
- 이후 `Address Editor`에서 주소 확인

---

## 5. 커스텀 7세그먼트 AXI IP 추가 (핵심)

이 단계가 `Basys3_advanc` Verilog 재사용 부분입니다.

## 5-1. IP Repository 등록
1. Vivado 메뉴 `Tools` → `Settings`
2. `IP` → `Repository`
3. `+` 버튼 클릭
4. 아래 경로 추가:
   - `C:\Users\Administrator\Desktop\Basys3_Vitis\hw\ip_repo`
5. `axi_sevenseg_v1_0` IP가 인식되는지 확인

## 5-2. IP 배치 및 연결
1. Block Design에 `axi_sevenseg_v1_0` 추가
2. `Run Connection Automation`으로 AXI4-Lite 연결 (S00_AXI, ACLK, ARESETN)
3. 수동으로 외부 포트 생성 (Make External)
   - `seg[6:0]`
   - `dp`
   - `an[3:0]`

## 5-3. 왜 커스텀 IP로 만들었나?
- Basys3의 7세그먼트는 멀티플렉싱 타이밍이 필요합니다.
- 소프트웨어가 타이밍을 직접 만들면 복잡하고 부정확해집니다.
- 따라서
  - **하드웨어(IP)**: 스캔/디코딩/핀 출력
  - **소프트웨어(Vitis)**: 표시할 값/모드 결정
으로 역할을 분리했습니다.

---

## 6. 제약 파일(XDC) 적용

## 6-1. XDC 추가
1. `Add Sources` → `Add or create constraints`
2. `hw/constr/basys3_microblaze.xdc` 추가

## 6-2. 주의사항 (중요)
- `Run Connection Automation`/Board Interface를 사용하면 clock/reset/UART/SW/LED/BTN 핀은 자동으로 연결되는 경우가 많습니다.
- 이 프로젝트의 XDC는 기본적으로 **7세그먼트 핀(`seg/an/dp`)만 강제**합니다.
- 만약 보드 자동 연결을 쓰지 않았다면 XDC의 주석 처리된 핀 제약을 해제해서 사용하세요.

---

## 7. 설계 검증 및 비트스트림 생성

## 7-1. Block Design 검증
1. `Validate Design` 실행
2. 경고/에러 확인 (특히 AXI clock/reset 미연결)

## 7-2. HDL Wrapper 생성
1. Sources 창에서 `system.bd` 우클릭
2. `Create HDL Wrapper` 선택
3. `Let Vivado manage wrapper and auto-update` 선택

## 7-3. 합성/구현/비트스트림
1. `Generate Bitstream` 클릭
2. 완료 후 Open Implemented Design (선택)

## 7-4. Address Editor 확인 (Vitis용)
`Address Editor`에서 아래 주소를 확인해 둡니다.
- `axi_gpio_leds` base address
- `axi_gpio_input` base address
- `axi_uartlite_0` base address
- `axi_sevenseg_0` base address

> `main.c`는 `xparameters.h` 매크로를 우선 사용하지만, 커스텀 IP 이름이 다르면 주소 매크로를 수정해야 할 수 있습니다.

---

## 8. 하드웨어 내보내기 (.xsa)

1. Vivado 메뉴 `File` → `Export` → `Export Hardware`
2. **Include bitstream** 선택 (반드시 체크)
3. 파일 이름 예: `basys3_microblaze_wrapper.xsa`
4. 내보내기 완료

이 `.xsa`가 Vitis 플랫폼 생성의 입력입니다.

---

## 9. Vitis 2022.2에서 소프트웨어 프로젝트 생성

## 9-1. 워크스페이스 실행
1. Vitis 2022.2 실행
2. 새 workspace 선택 (예: `C:\work\basys3_vitis_ws`)

## 9-2. 플랫폼 프로젝트 생성
1. `Create Platform Project`
2. 이름 예: `basys3_mb_platform`
3. `Create from hardware specification (XSA)` 선택
4. Vivado에서 내보낸 `.xsa` 지정
5. Processor: `microblaze_0` (자동 선택)
6. OS: `standalone`
7. Finish 후 Build

## 9-3. 애플리케이션 프로젝트 생성
1. `Create Application Project`
2. 플랫폼: 방금 만든 `basys3_mb_platform`
3. 이름 예: `basys3_peripheral_app`
4. 템플릿: `Empty Application` 또는 `Hello World`
5. Finish

## 9-4. 소스 코드 반영
1. 생성된 앱의 `src` 폴더에 `main.c`를 추가
2. 이 패키지의 `sw/app/src/main.c` 내용을 복사
3. 기존 `helloworld.c`가 있으면 제외/삭제

## 9-5. 빌드
- 앱 프로젝트 `Build`
- BSP에 `xgpio`, `uartlite`가 포함되어 있어야 함 (보통 자동 포함)

---

## 10. 실행 (FPGA 다운로드 + 펌웨어 실행)

## 10-1. 하드웨어 연결
1. Basys3 USB 연결
2. 전원 ON
3. JP1은 JTAG 모드 확인 (일반적으로 JTAG 사용)

## 10-2. 실행
1. Vitis에서 애플리케이션 우클릭
2. `Run As` → `Launch Hardware`
3. FPGA 프로그래밍 + ELF 다운로드 + 실행이 순서대로 진행됨

## 10-3. UART 터미널 확인
Vitis Serial Terminal 또는 PuTTY/Tera Term 사용
- Baud: 9600
- Data: 8
- Parity: None
- Stop: 1

부팅 메시지와 모드/상태 로그가 출력됩니다.

---

## 11. 동작 테스트 방법

## 11-1. 기본 테스트
- `SW[15:14]=00` (SWITCH 모드)
  - 스위치를 바꾸면 LED와 7세그먼트가 즉시 바뀜
- `SW[15:14]=01` (COUNTER 모드)
  - 7세그먼트 숫자 증가
  - `SW[1:0]`으로 속도 변경
  - `SW[7]`로 LED 표시 방식 변경
- `SW[15:14]=10` (MANUAL 모드)
  - `BTNR`: +1
  - `BTNL`: -1
  - `BTNU`: 현재 스위치값 로드
  - `BTND`: 리셋

## 11-2. 공통 버튼
- `BTNC`: LED 반전 (누르는 동안)
- `BTND`: 카운터/수동값 리셋

---

## 12. 자주 발생하는 문제와 해결

## 12-1. 빌드 에러: GPIO/UART device ID 매크로 없음
- 원인: Vivado에서 IP 이름이 예제와 다름
- 해결: `xparameters.h`에서 실제 매크로명 확인 후 `main.c` 상단 매크로 수정

## 12.2. 7세그먼트가 안 켜짐
- 원인 1: `seg/an/dp` 포트가 XDC와 미연결
- 원인 2: 커스텀 IP 베이스 주소 불일치
- 해결:
  - Block Design에서 외부 포트 이름 확인 (`seg`, `an`, `dp`)
  - `xparameters.h`의 `AXI_SEVENSEG` base address 확인

## 12-3. UART 출력이 안 보임
- 원인: COM 포트/보드레이트 불일치
- 해결: 9600 8N1 설정 확인, 올바른 COM 포트 선택

## 12-4. 버튼이 너무 민감함 (바운싱)
- 원인: 펌웨어 단순 폴링 + 기계식 버튼 바운스
- 해결: 디바운스 타이머 추가, 소프트웨어 디바운스 로직 추가, AXI GPIO interrupt 사용

## 12-5. ELF 실행 시 BRAM 부족
- 원인: MicroBlaze local memory가 작음
- 해결: Block Automation에서 Local Memory를 64KB 이상으로 설정

---

## 13. 설계 포인트 (왜 이렇게 나눴는가)

### 하드웨어가 담당하는 것
- 7세그먼트 멀티플렉싱 스캔 (시간 민감)
- HEX → 7세그먼트 패턴 디코딩 (`seven_segment_decoder.v` 재사용)
- AXI 레지스터 인터페이스 제공

### 펌웨어가 담당하는 것
- 어떤 값을 표시할지 결정 (모드/상태머신)
- 스위치/버튼 의미 해석
- LED 출력 정책
- 디버그 메시지 출력

이 분리 덕분에 기능 변경(예: 모드 추가, 버튼 동작 변경)을 **비트스트림 재생성 없이 펌웨어만 수정**해서 빠르게 실험할 수 있습니다.
