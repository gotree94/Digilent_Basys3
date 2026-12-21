# Basys3 Basic Verilog Examples

Digilent **Basys3 (Xilinx Artix-7 XC7A35T-1CPG236C)** 보드를 이용한 Verilog HDL 기초 교육용 예제 모음입니다.  
주변장치(LED, 스위치, 버튼, 7세그먼트 디스플레이)를 **간단한 것부터 순서대로** 제어하며 디지털 논리와 HDL 기본기를 익히는 것을 목표로 합니다.

## 대상 보드 정보

| 항목 | 내용 |
|---|---|
| 보드 | Digilent Basys3 |
| FPGA | Xilinx Artix-7 XC7A35T-1CPG236C |
| 시스템 클럭 | 100 MHz (`clk`, W5 핀) |
| LED | 16개 (`LD0`~`LD15`) |
| 슬라이드 스위치 | 16개 (`SW0`~`SW15`) |
| 푸시 버튼 | 5개 (`BTNU/BTNL/BTNR/BTND/BTNC`) |
| 7세그먼트 표시장치 | 4자리, 공통 애노드(Active-Low), 소수점 포함 |
| 개발 도구 | Xilinx Vivado (권장: 2020.2 이상) |

> 참고: Basys3의 7세그먼트는 **애노드(anode) 선택 신호가 Active-Low**, **세그먼트(cathode) 신호도 Active-Low** 입니다. 즉 `0`이 켜짐(ON)을 의미합니다.

## 예제 목록 (학습 순서)

| No. | 프로젝트 | 핵심 개념 | 사용하는 주변장치 |
|---:|---|---|---|
| 01 | [01_led_basic](./01_led_basic/README.md) | 출력 포트, 상수 할당, 조합 논리 기초 | LED |
| 02 | [02_switch_to_led](./02_switch_to_led/README.md) | 입력 포트, 조합 할당(`assign`) | SW, LED |
| 03 | [03_switch_logic](./03_switch_logic/README.md) | AND/OR/XOR/NOT 등 논리 연산 | SW, LED |
| 04 | [04_button_edge_toggle](./04_button_edge_toggle/README.md) | 동기식 설계, 2-FF 동기화, 디바운스, 에지 검출 | CLK, BTN, LED |
| 05 | [05_clock_blink](./05_clock_blink/README.md) | 클럭 분주, 카운터, 순차 논리 | CLK, BTN, LED |
| 06 | [06_seven_segment_basic](./06_seven_segment_basic/README.md) | 7세그먼트 디코딩, 다중화(멀티플렉싱) | CLK, 7-SEG |
| 07 | [07_seven_segment_hex](./07_seven_segment_hex/README.md) | 입력값의 16진 표시, 함수/케이스문 활용 | CLK, SW, 7-SEG |
| 08 | [08_counter_7seg](./08_counter_7seg/README.md) | 분주+카운터+표시 통합, enable/reset 제어 | CLK, SW, BTN, 7-SEG |

## 디렉터리 구조

각 프로젝트는 동일한 구조를 따릅니다.

```text
Basys3_basic/
├── README.md
├── 01_led_basic/
│   ├── README.md          # 프로젝트 설명 (목표, 원리, 실습 방법)
│   ├── src/               # 합성 가능한 Verilog 소스 (.v)
│   ├── constr/            # Basys3 제약 파일 (.xdc)
│   └── sim/               # 시뮬레이션용 테스트벤치 (tb_*.v)
├── 02_switch_to_led/
│   └── ...
└── ...
```

## Vivado에서 프로젝트 만드는 방법 (공통)

1. **Vivado 실행** → `Create Project`
2. 프로젝트 이름/경로 지정 (예: `prj_01_led_basic`)
3. **Project Type**: `RTL Project` 선택, `Do not specify sources at this time`은 체크 해제해도 됨
4. **Add Sources**: 해당 예제의 `src/*.v` 파일 추가
5. **Add Constraints**: 해당 예제의 `constr/*.xdc` 파일 추가
6. **Default Part** 선택: `Boards` 탭에서 `Basys3` 선택 (또는 Parts에서 `xc7a35tcpg236-1` 선택)
7. `Finish` 후 **Flow Navigator**에서 다음 순서로 진행:
   - `Run Simulation` → `Run Behavioral Simulation` (테스트벤치가 있는 경우)
   - `Run Synthesis`
   - `Run Implementation`
   - `Generate Bitstream`
   - `Open Hardware Manager` → 보드 연결 → `Program Device`

> 주의: 각 프로젝트의 최상위(Top) 모듈 이름은 소스 파일의 모듈 이름과 동일합니다. Vivado에서 Top이 다르게 잡히면 `Sources` 창에서 해당 모듈을 우클릭 → `Set as Top`을 선택하세요.

## 시뮬레이션 팁

- `sim/tb_*.v` 파일을 **Simulation Sources**에 추가합니다.
- 클럭이 필요한 예제(04~08)는 테스트벤치에서 클럭을 생성합니다.
- `Run Behavioral Simulation`으로 파형을 확인한 뒤, 신호(LED/seg/an 등)를 waveform에 추가해 동작을 검증합니다.

## 학습 포인트 요약

- **조합 논리**: 입력이 바뀌면 출력이 즉시 결정 (`assign`, `always @(*)`)
- **순차 논리**: 클럭 엣지에서 상태가 갱신 (`always @(posedge clk)`)
- **동기화/디바운스**: 비동기 입력(버튼)을 안전하게 다루는 기본 기법
- **클럭 분주**: 빠른 시스템 클럭에서 사람이 인지 가능한 속도의 신호 만들기
- **다중화(Multiplexing)**: 제한된 핀으로 여러 자리 7세그먼트를 구동하는 원리

## 확장 실습 아이디어

- 버튼 2개로 업/다운 카운터 만들기
- 7세그먼트에 분/초 스톱워치 표시하기
- 스위치로 LED 패턴(쉬프트/점멸 속도) 선택하기
- PWM으로 LED 밝기 조절하기

---
작성 목적: Basys3 입문자용 Verilog 실습 자료  
구성: 8개 단계별 예제 (소스 + XDC + 테스트벤치 + 프로젝트별 README)
