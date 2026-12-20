# 03. 스위치 논리 연산 (AND / OR / XOR / NOT)

## 학습 목표
- 기본 논리 게이트(AND, OR, XOR, NOT)의 동작을 Verilog로 구현한다.
- 비트 단위 연산자(`&`, `|`, `^`, `~`)의 사용법을 익힌다.
- 단일 비트 연산과 벡터(비트와이즈) 연산의 차이를 이해한다.

## 사용 주변장치
- **슬라이드 스위치 16개**: `SW0` ~ `SW15`
- **LED 16개**: `LD0` ~ `LD15`

## 동작 원리
스위치 입력을 조합해 논리 연산 결과를 LED에 표시합니다.

### 단일 비트 연산 (SW0, SW1 사용)
| LED | 동작 | 설명 |
|---|---|---|
| LD0 | `SW0 AND SW1` | 둘 다 1일 때만 켜짐 |
| LD1 | `SW0 OR  SW1` | 하나라도 1이면 켜짐 |
| LD2 | `SW0 XOR SW1` | 서로 다를 때 켜짐 |
| LD3 | `NOT SW0`     | SW0이 꺼지면 켜짐 |

### 비트와이즈 연산 (SW7:4 와 SW11:8 사용)
| LED | 동작 | 설명 |
|---|---|---|
| LD7:LD4   | `SW7:4  AND SW11:8` | 4비트씩 AND |
| LD11:LD8  | `SW7:4  OR  SW11:8` | 4비트씩 OR  |
| LD15:LD12 | `SW7:4  XOR SW11:8` | 4비트씩 XOR |

## 소스 파일
- `src/switch_logic.v` : 논리 연산 모듈
- `constr/basys3_03_switch_logic.xdc` : 스위치/LED 핀 제약 파일
- `sim/tb_switch_logic.v` : 주요 입력 조합을 검증하는 테스트벤치

## 핵심 코드 설명
```verilog
assign led[0] = sw[0] & sw[1];   // AND
assign led[1] = sw[0] | sw[1];   // OR
assign led[2] = sw[0] ^ sw[1];   // XOR
assign led[3] = ~sw[0];          // NOT

assign led[7:4]   = sw[7:4] & sw[11:8]; // 비트와이즈 AND
```
- `&`, `|`, `^`는 피연산자가 벡터일 때 **비트별(bitwise)** 연산을 수행합니다.
- 논리 연산자(`&&`, `||`, `!`)와 혼동하지 않도록 주의하세요.

## Vivado 실습 절차
1. 새 RTL 프로젝트 생성
2. `src/switch_logic.v`, `constr/basys3_03_switch_logic.xdc` 추가
3. `sim/tb_switch_logic.v`로 시뮬레이션하여 진리표 확인
4. Bitstream 생성 후 보드 프로그래밍

## 보드에서 확인해 보기
1. SW0, SW1만 조작하며 LD0~LD3의 변화를 관찰 (진리표와 비교)
2. SW7:4에 `1010`, SW11:8에 `1100`을 설정하고 LD4~LD15 결과 확인

## 확장 실습
- NAND, NOR, XNOR을 추가해 보세요 (`~(a & b)`, `~(a | b)`, `~(a ^ b)`).
- 2비트 비교기(같으면 LED ON)를 만들어 보세요.
