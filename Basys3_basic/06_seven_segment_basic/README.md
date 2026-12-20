# 06. 7세그먼트 기본 표시 (고정 값)

## 학습 목표
- 7세그먼트 디스플레이의 구조(세그먼트/애노드, Active-Low)를 이해한다.
- 16진수(0~F) 값을 7세그먼트 패턴으로 디코딩하는 방법을 배운다.
- 여러 자릿수를 빠르게 번갈아 켜는 **다중화(multiplexing, scanning)** 원리를 익힌다.
- 클럭 분주를 이용해 표시 주사(refresh) 타이밍을 만든다.

## 사용 주변장치
- **시스템 클럭**: 100 MHz
- **푸시 버튼**: `BTNU` (리셋)
- **7세그먼트 표시장치**: 4자리 (AN0~AN3, SEG A~G, DP)

## 동작 원리

### Basys3 7세그먼트 구조
- 4자리 공통 애노드(Common Anode) 방식
- **애노드(AN0~AN3)**: Active-Low → `0`이면 해당 자리 활성화
- **세그먼트(CA~CG, DP)**: Active-Low → `0`이면 해당 세그먼트 점등
- 세그먼트 순서: `seg[6:0] = {g, f, e, d, c, b, a}`

### 다중화(스캐닝)
4개의 자리가 세그먼트 핀을 공유하므로, 동시에 서로 다른 숫자를 표시할 수 없습니다. 대신:
1. AN0만 켜고 '0' 패턴 출력
2. AN1만 켜고 '1' 패턴 출력
3. AN2만 켜고 '2' 패턴 출력
4. AN3만 켜고 '3' 패턴 출력
5. 이 과정을 충분히 빠르게(예: 전체 1kHz) 반복

사람의 눈에는 잔상 효과로 4자리가 동시에 켜진 것처럼 보입니다.

### 이 예제의 표시 내용
- 오른쪽부터 왼쪽으로 `0 1 2 3` 이 표시됩니다 (`AN0=0`, `AN1=1`, `AN2=2`, `AN3=3`).
- AN3(왼쪽 끝) 자리에는 소수점(DP)을 켜서 DP 제어도 함께 확인합니다.

## 소스 파일
- `src/sevenseg_basic.v` : 7세그 스캔/디코딩 모듈
- `constr/basys3_06_seven_segment_basic.xdc` : 클럭/7세그 핀 제약
- `sim/tb_sevenseg_basic.v` : 스캔 동작 확인 테스트벤치

## 핵심 코드 설명
```verilog
// 자리 선택에 따라 표시할 값과 애노드 결정
case (digit_sel)
    2'd0: begin an_reg = 4'b1110; hex_value = 4'h0; end // AN0
    2'd1: begin an_reg = 4'b1101; hex_value = 4'h1; end // AN1
    2'd2: begin an_reg = 4'b1011; hex_value = 4'h2; end // AN2
    default: begin an_reg = 4'b0111; hex_value = 4'h3; end // AN3
endcase
```

## Vivado 실습 절차
1. 새 RTL 프로젝트 생성
2. `src/sevenseg_basic.v`, `constr/basys3_06_seven_segment_basic.xdc` 추가
3. 시뮬레이션에서 `an`이 순차적으로 `1110→1101→1011→0111`로 바뀌는지 확인
4. Bitstream 생성 후 보드 프로그래밍

## 보드에서 확인해 보기
- 7세그먼트에 `3210`이 표시됩니다(왼쪽 자리에 점이 켜짐).

## 확장 실습
- 표시 값을 `2026`, `ABCD` 등으로 바꿔 보세요.
- 소수점 위치를 바꿔 보세요.
- 새로고침 주파수를 매우 낮춰(예: 2Hz) 스캐닝 현상을 눈으로 확인해 보세요.
