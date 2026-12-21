# Basys3 + Xilinx Vitis 2022.2 소프트웨어 제어 프로젝트

이 폴더는 **Digilent Basys3** 보드에서 **MicroBlaze 소프트 프로세서 + AXI 주변장치 + Vitis 2022.2 펌웨어**로 주변장치를 제어하는 예제 프로젝트 패키지입니다.

요청사항에 맞게 다음을 반영했습니다.

- `C:\Users\Administrator\Desktop\Basys3_advanc`에 정리된 주변장치용 Verilog 코드 중 **7세그먼트 디코더(`seven_segment_decoder.v`)를 재사용**
- 재사용한 Verilog를 **AXI4-Lite 커스텀 IP**로 감싸서 MicroBlaze가 레지스터로 제어
- **최종 주변장치 제어는 Vitis 펌웨어(`main.c`)에서 수행**
- Vivado 2022.2 / Vitis 2022.2 기준 작업 절차를 상세 Markdown으로 정리

---

## 1. 프로젝트 목표

Basys3의 주변장치(LED, 스위치, 버튼, 7세그먼트)를 하드웨어만으로 고정 동작시키지 않고, **소프트웨어(펌웨어)가 동작 모드와 출력값을 결정**하도록 구성합니다.

### 최종 동작 (펌웨어 기준)
- `SWITCH` 모드: 스위치 값을 LED와 7세그먼트(HEX)에 표시
- `COUNTER` 모드: 펌웨어 카운터 값을 7세그먼트에 표시, LED는 패턴/카운터 표시
- `MANUAL` 모드: 버튼으로 수동 증가/감소한 값을 LED/7세그먼트에 표시
- `BTN` 입력으로 모드 전환/리셋/반전 수행
- UART로 상태 로그 출력

---

## 2. 사용 환경

- **Board**: Digilent Basys3 (XC7A35T-CPG236-1)
- **Vivado**: 2022.2
- **Vitis**: 2022.2
- **Processor**: MicroBlaze (soft processor)
- **OS/BSP**: Standalone
- **통신**: USB-UART (AXI Uartlite), 9600 baud

> 주의: 이 폴더는 소스/문서/설계 패키지입니다. 이 환경에서는 Vivado/Vitis를 실제 실행해서 비트스트림 빌드를 수행하지 않았으므로, 아래 절차대로 사용자가 Vivado/Vitis에서 생성/빌드해야 합니다.

---

## 3. 폴더 구조

```text
Basys3_Vitis/
├── README.md
├── docs/
│   ├── Vivado_Vitis_Basys3_Project_Guide.md      # 상세 제작 절차 (핵심)
│   └── Register_Map_and_Firmware.md              # 레지스터맵/펌웨어 설명
├── hw/
│   ├── rtl/
│   │   └── seven_segment_decoder.v               # Basys3_advanc에서 재사용한 디코더
│   ├── ip_repo/
│   │   └── axi_sevenseg_1.0/
│   │       └── hdl/
│   │           ├── axi_sevenseg_v1_0.v           # AXI4-Lite 7세그먼트 IP 탑
│   │           ├── axi_sevenseg_v1_0_S00_AXI.v   # AXI 레지스터/버스 인터페이스
│   │           └── seven_segment_decoder.v       # 재사용 디코더(패키징용 복사본)
│   └── constr/
│       └── basys3_microblaze.xdc                 # 7세그먼트 핀 제약 (보드 자동연결 보완)
└── sw/
    └── app/
        └── src/
            └── main.c                            # Vitis 펌웨어 (최종 제어 로직)
```

---

## 4. Basys3_advanc 코드 재사용 내역

### 재사용한 원본 코드
- 원본: `C:\Users\Administrator\Desktop\Basys3_advanc\01_stopwatch_reaction_game\src\seven_segment_decoder.v`
- 용도: 4비트 HEX 값을 Basys3 7세그먼트 cathode 패턴(active-low)으로 변환

### 재사용 방식
1. `seven_segment_decoder.v`를 그대로 복사/사용
2. `axi_sevenseg_v1_0.v` 내부에서 이 디코더를 인스턴스화
3. AXI 레지스터(펌웨어가 write)로 받은 숫자값을 하드웨어 스캔 로직이 표시
4. 즉, **표시 타이밍(스캔)은 하드웨어**, **무엇을 표시할지(모드/값)는 펌웨어**가 담당

이 구조는 교육적으로도 좋습니다.
- 하드웨어: 타이밍/디코딩/핀 제어
- 소프트웨어: 애플리케이션 로직/모드 제어/UI 정책

---

## 5. 시스템 아키텍처 (권장)

```text
                        +----------------------+
                        |      MicroBlaze      |
                        |  (Vitis Firmware)    |
                        +----------+-----------+
                                   | AXI4-Lite
        ---------------------------------------------------------------
        |                 |                    |                     |
+---------------+ +---------------+    +---------------+    +-------------------+
| AXI GPIO LEDs | | AXI GPIO IN   |    | AXI UARTLITE  |    | Custom AXI7SEG IP |
| 16-bit output | | CH1: SW(16)   |    | USB-UART      |    | (reused decoder)  |
|               | | CH2: BTN(5)   |    | 9600 baud     |    | seg/an/dp outputs |
+-------+-------+ +-------+-------+    +-------+-------+    +---------+---------+
        |                 |                    |                      |
      LEDs             SW/BTN                  PC TTY              7-Segment
```

---

## 6. 빠른 시작 (요약)

1. **Vivado 2022.2**에서 Basys3용 MicroBlaze Block Design 생성
2. AXI GPIO(LED), AXI GPIO(SW/BTN), AXI Uartlite 추가
3. `hw/ip_repo/axi_sevenseg_1.0`를 IP Repository로 추가하고 커스텀 7세그 IP 배치
4. `seg/an/dp` 외부 포트 연결 + `hw/constr/basys3_microblaze.xdc` 적용
5. Bitstream 생성 후 **Export Hardware (Include bitstream)** → `.xsa` 생성
6. **Vitis 2022.2**에서 `.xsa` 기반 Platform 생성
7. Application 프로젝트 생성 후 `sw/app/src/main.c` 내용으로 교체
8. Build → Program FPGA → Run

자세한 단계는 아래 문서를 따라가면 됩니다.

- `docs/Vivado_Vitis_Basys3_Project_Guide.md` (상세 단계)
- `docs/Register_Map_and_Firmware.md` (레지스터/코드 설명)

---

## 7. 펌웨어 제어 방식 (핵심)

펌웨어(`main.c`)는 주기적으로(50ms) 아래를 수행합니다.

1. 스위치/버튼 입력 읽기 (`XGpio_DiscreteRead`)
2. 버튼 상승엣지로 모드 전환/명령 처리
3. 모드에 따라 LED 출력값 계산 (`XGpio_DiscreteWrite`)
4. 7세그먼트 표시값 계산 후 AXI 레지스터 write (`Xil_Out32`)
5. UART로 상태 로그 출력 (`xil_printf`)

즉, **하드웨어 IP는 제어 인터페이스를 제공**하고, 실제 동작 정책은 펌웨어가 결정합니다.

---

## 8. 참고/주의사항

- `Basys3_advanc`의 원본 코드는 교육용 데모 성격이 강하며, 본 프로젝트에서는 그중 7세그먼트 디코더를 **재사용 가능한 형태**로 분리해 AXI IP에 통합했습니다.
- `COUNTER` 모드의 속도는 펌웨어 루프(`usleep`) 기반이므로 정확한 실시간 타이머가 아니라 데모용입니다.
- 정밀 타이밍이 필요하면 `AXI Timer`를 추가해 인터럽트 기반으로 확장하는 것을 권장합니다.
- Vitis 프로젝트 생성 후 `xparameters.h`의 장치 ID/베이스주소 이름이 다를 수 있으므로 `main.c` 상단 매크로를 확인하세요.

---

## 9. 다음 확장 아이디어

- AXI Timer 추가: 버튼 디바운스/주기 제어를 타이머 인터럽트 기반으로 개선
- UART 명령 인터페이스 추가: PC에서 `mode=1`, `set=0x1234` 같은 명령 수신
- PWM IP 추가: LED 밝기 제어를 소프트웨어로 조절
- Stopwatch IP 추가: `Basys3_advanc`의 카운터/타이머 개념을 AXI 타이머 주변장치로 확장
