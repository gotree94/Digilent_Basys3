# 레지스터 맵 및 펌웨어 설명

이 문서는 커스텀 AXI 7세그먼트 IP(`axi_sevenseg_1.0`)의 레지스터 구조와 `sw/app/src/main.c`의 제어 흐름을 설명합니다.

---

## 1. 커스텀 AXI 7세그먼트 IP 개요

### 1-1. 역할
- MicroBlaze가 AXI4-Lite로 숫자/제어값을 쓰면
- 하드웨어가 Basys3 7세그먼트를 멀티플렉싱 방식으로 구동

### 1-2. 재사용 코드
- `seven_segment_decoder.v` (출처: `Basys3_advanc/01_stopwatch_reaction_game/src/seven_segment_decoder.v`)
- 기능: 4비트 HEX 입력 → 7세그먼트 cathode 패턴(active-low) 출력

### 1-3. 파일 구성
- `axi_sevenseg_v1_0.v`
  - AXI 슬레이브 모듈 + 7세그먼트 스캔 로직 + 디코더 연결
- `axi_sevenseg_v1_0_S00_AXI.v`
  - AXI4-Lite 쓰기/읽기 채널 처리
  - 슬레이브 레지스터 4개 구현
- `seven_segment_decoder.v`
  - 디코더(재사용)

---

## 2. 레지스터 맵

기준 주소: `SSEG_BASEADDR` (`xparameters.h`의 `XPAR_AXI_SEVENSEG_0_*` 매크로 사용)

| 오프셋 | 이름 | 접근 | 설명 |
|---:|---|:---:|---|
| `0x00` | `DIGITS` | R/W | 표시할 4자리 HEX 숫자 |
| `0x04` | `CTRL` | R/W | 표시 enable, decimal point 마스크 |
| `0x08` | `STATUS` | R | 내부 refresh counter 스냅샷(디버그용) |
| `0x0C` | `RSVD` | R/W | 예비 레지스터 |

### 2-1. `DIGITS` (0x00)
- `[3:0]`   : Digit0 (AN0, 가장 오른쪽)
- `[7:4]`   : Digit1 (AN1)
- `[11:8]`  : Digit2 (AN2)
- `[15:12]` : Digit3 (AN3, 가장 왼쪽)
- `[31:16]` : Reserved

예: `0x0000BEEF` → `B E E F` 표시

### 2-2. `CTRL` (0x04)
- `[3:0]` : DP mask (active-low)
  - bit0 = DP0(AN0), bit1 = DP1(AN1), bit2 = DP2(AN2), bit3 = DP3(AN3)
  - `1` = DP 꺼짐, `0` = DP 켜짐
- `[4]`   : Display enable
  - `1` = 표시 ON
  - `0` = 표시 OFF (모든 세그먼트/자리 OFF)
- `[31:5]`: Reserved

예:
- `0x1F` (`0b1_1111`) = enable ON, DP 모두 OFF
- `0x1E` (`0b1_1110`) = enable ON, DP0만 ON

### 2-3. `STATUS` (0x08)
- `[15:0]` : refresh counter snapshot
- 하드웨어 스캔 카운터 동작 확인용 (디버그/관찰용)

---

## 3. 펌웨어(`main.c`) 동작 구조

## 3-1. 초기화
1. AXI GPIO(LED) 초기화 및 출력 방향 설정
2. AXI GPIO(입력) 초기화
   - CH1 = 스위치 입력
   - CH2 = 버튼 입력
3. 7세그먼트 초기값 출력 (`2022` → `0000`)
4. UART로 메뉴 출력

## 3-2. 메인 루프 (50ms 주기)
1. 스위치/버튼 읽기
2. 모드 판정 (`SW[15:14]`)
3. 버튼 엣지 검출(리셋/수동 조작)
4. 모드별 출력값 계산
5. LED/7세그먼트 업데이트
6. 주기적 상태 로그 출력

---

## 4. 모드별 제어 로직

### 4-1. SWITCH 모드 (`SW[15:14]=00`)
- LED: `SW[15:0]` 그대로 출력 (BTNC 누르면 반전)
- 7세그먼트: `SW[15:0]` HEX 표시

### 4-2. COUNTER 모드 (`SW[15:14]=01`)
- 펌웨어 카운터 `counter`를 주기적으로 증가
- 속도 선택: `SW[1:0]`
  - `00`: 느림
  - `01`: 보통
  - `10`: 빠름
  - `11`: 매우 빠름
- LED 표시 방식
  - `SW[7]=0`: 쉬프트 패턴
  - `SW[7]=1`: counter 값 미러링
- 7세그먼트: counter HEX 표시 + DP0 토글

### 4-3. MANUAL 모드 (`SW[15:14]=10` 또는 `11`)
- `BTNR` 상승엣지: `manual_value + 1`
- `BTNL` 상승엣지: `manual_value - 1`
- `BTNU` 상승엣지: `manual_value = SW[15:0]` 로드
- `BTND` 상승엣지: counter/manual_value 리셋
- LED/7세그먼트: `manual_value` 표시

---

## 5. 펌웨어에서 중요한 포인트

## 5-1. 레지스터 접근 방식
- `Xil_Out32()` / `Xil_In32()` 사용
- 커스텀 IP는 메모리 맵 방식으로 제어 가능

예:
```c
SSEG_WR(SSEG_REG_DIGITS, 0x1234);
SSEG_WR(SSEG_REG_CTRL, 0x1F); // enable + dp off
```

## 5-2. 버튼 엣지 검출
- 단순 레벨 입력만 쓰면 누르고 있는 동안 반복 동작할 수 있음
- `rising_edge()` 함수로 "눌리는 순간"만 처리

## 5-3. 소프트웨어 중심 제어
- 하드웨어는 주변장치 구동 기능만 제공
- 모드 전환/값 선택/표시 정책은 펌웨어가 담당
- 따라서 애플리케이션 변경 시 펌웨어 수정만으로 동작 변경 가능

---

## 6. 확장 시 권장 사항

### 6-1. AXI Timer 추가
현재는 `usleep(50000)` 기반 폴링 루프입니다.
정확한 주기 제어나 입력 디바운스를 위해 AXI Timer 인터럽트를 권장합니다.

### 6-2. UART 명령 파서 추가
예:
- `M0` : SWITCH 모드
- `M1` : COUNTER 모드
- `D1234` : 7세그먼트에 0x1234 표시

### 6-3. 인터럽트 기반 버튼 처리
AXI GPIO interrupt를 붙이면 폴링 부담을 줄이고 반응성을 높일 수 있습니다.
