# 01. Stopwatch Reaction Game (스톱워치 반응속도 게임)

Basys3의 버튼, 7세그먼트, LED를 이용한 **반응속도 측정 게임** 예제입니다.  
원본 Digilent 프로젝트(`Basys-3-Stopwatch-hw`)를 기준으로, 학습용으로 구조를 이해하기 쉽게 정리했습니다.

## 프로젝트 목표
- 100MHz 클럭을 이용해 `1kHz`, `10Hz` 타이밍 신호를 생성한다.
- 버튼 디바운싱(노이즈 제거)을 적용한다.
- BCD 카운터로 0.1초 단위 시간을 7세그먼트에 표시한다.
- FSM(유한 상태 머신)으로 게임 상태를 제어한다.
- LED 게이지로 반응 시간(성공/실패) 피드백을 제공한다.

## 사용 주변장치
- `clk` (100MHz)
- `btnU(reset)` = `BTND` 핀
- `start_btn` = `BTNR`
- `stop_btn` = `BTNL`
- `an[3:0]`, `seg[6:0]`, `dp` (7세그먼트)
- `led[15:0]` (진행 게이지)

## 파일 구성
- `src/top.v` : 최상위 모듈 (모든 하위 모듈 연결)
- `src/counter.v` : 범용 업카운터 (파라미터화)
- `src/updown_counter.v` : 업/다운 카운터 (LED 게이지용)
- `src/bcd_counter.v` : 4자리 BCD 카운터 (0.1초 단위 시간)
- `src/debouncer.v` : 버튼 디바운서
- `src/seven_segment_decoder.v` : 4비트 숫자 → 7세그먼트 디코드
- `src/timer_fsm.v` : Verilog FSM 버전(참고용)
- `src/timer_fsm_sv.sv` : SystemVerilog FSM 버전 (**top에서 실제 사용**)
- `constr/basys3_stopwatch.xdc` : Basys3 핀 제약
- `sim/top_sim_tb.v` : 기본 시뮬레이션(너무 빨리 멈추는 실패 케이스)
- `sim/top_sim_pass_tb.v` : 성공 케이스 시뮬레이션
- `sim/real_time_sim_tb.v` : 실시간에 가까운 파라미터 시뮬레이션
- `sim/late_fail_sim_tb.v` : 지연 실패 케이스

## 게임 동작 규칙 (핵심)

`timer_fsm_sv.sv` 기준 동작:

1. **IDLE**
- `start` 버튼을 누르면 `RUNNING`으로 진입
- BCD 시간 표시를 클리어

2. **RUNNING**
- 10Hz 스트로브마다 BCD 시간이 증가
- 동시에 LED 게이지 카운터가 증가(목표치까지)
- `stop`을 누르면 판정:
  - `timer_carry == 1` (목표 타이밍 도달 상태) 이면 **BLINKING(성공)**
  - 아니면 **FAIL(실패, 너무 빠름)**
- 목표 타이밍을 넘기면(실행 중 carry 발생) **FAIL**

3. **BLINKING (성공)**
- LED를 깜빡이며 성공 연출
- 일정 횟수 후 `RESTART`로 이동

4. **RESTART**
- 다시 `start`를 누르면 재시작

5. **FAIL (실패)**
- LED 게이지를 감소시키며 종료 연출
- 게이지가 0이 되면 `IDLE`로 복귀

## 핵심 블록 설명

### 1) 클럭 분주 (1kHz, 10Hz 스트로브)
`top.v`에서 `counter` 모듈을 두 번 사용합니다.

- `khz_inst`: 100MHz → 1kHz 펄스(`khz_strobe`)
- `ten_hz_inst`: 1kHz 펄스 100개 카운트 → 10Hz 펄스(`ten_hz_tc`)
- `ten_hz_strobe = ten_hz_tc & khz_strobe` 로 1클럭 펄스 형태 정리

이렇게 만든 `ten_hz_strobe`가 게임의 "틱"(0.1초 단위) 역할을 합니다.

### 2) 버튼 디바운서
기계식 버튼은 바운싱이 있으므로 `debouncer.v`를 통해 안정화합니다.
- 입력이 현재 출력과 다르면 카운터 시작
- 일정 시간(`noise_period`) 동안 유지되면 출력 갱신

### 3) BCD 카운터 (시간 표시)
`bcd_counter.v`는 4자리(각 4비트) BCD 카운터입니다.
- 각 자리마다 `counter` 1개 사용
- 하위 자리 carry가 나와야 상위 자리 enable

표시 범위는 `0000 ~ 9999` (0.1초 단위면 000.0 ~ 999.9초 형태로 해석 가능)

### 4) 7세그먼트 멀티플렉싱
`digit_select_inst`가 `khz_strobe`마다 표시 자리를 순환합니다.
- 한 순간에는 한 자리만 ON
- 빠르게 반복하여 4자리가 동시에 보이도록 함

`dp`는 `an[1]`에 연결되어 소수점 위치를 고정합니다(0.1초 표시용).

### 5) LED 게이지 (업/다운 카운터)
`updown_counter.v`가 게이지 레벨을 만들고, `top.v`의 `case`문이 레벨을 막대 LED 패턴으로 변환합니다.
- RUNNING: 증가
- FAIL: 감소
- BLINKING: 점멸 패턴용 토글 동작

## 핵심 코드 해설 (코멘트)

### `top.v` - 타이밍 생성과 스트로브 정리
```verilog
// 100MHz 클럭을 1kHz 펄스로 분주
counter #(.width(32)) khz_inst (
    .clk        (clk),
    .reset      (1'b0),
    .enable     (1'b1),
    .high_count (clk_freq / 1000 - 1), // 100MHz/1000 - 1 = 99999
    .count_out  (),
    .carry_out  (khz_strobe)            // 1kHz 시점에 1클럭 펄스
);

// 1kHz 펄스를 100번 세어 10Hz(0.1초) 타이밍 생성
counter #(.width(32)) ten_hz_inst (
    .clk        (clk),
    .reset      (reset | ten_hz_clear),
    .enable     (khz_strobe),
    .high_count (99),
    .count_out  (),
    .carry_out  (ten_hz_tc)
);

// khz_strobe와 AND해서 1클럭 폭의 10Hz 스트로브로 정리
assign ten_hz_strobe = ten_hz_tc & khz_strobe;
```

### `top.v` - 7세그먼트 자리 선택(멀티플렉싱)
```verilog
// khz_strobe마다 digit_select를 0~3 순환
counter #(.width(2)) digit_select_inst (
    .clk        (clk),
    .reset      (1'b0),
    .enable     (khz_strobe),
    .high_count (2'd3),
    .count_out  (digit_select),
    .carry_out  ()
);

// 현재 선택된 자리에 표시할 BCD 숫자 선택
always @(*) begin
    case (digit_select)
        0: active_digit = digits[3:0];    // 0.1초 자리
        1: active_digit = digits[7:4];    // 1초 자리
        2: active_digit = digits[11:8];   // 10초 자리
        3: active_digit = digits[15:12];  // 100초 자리
    endcase
end

// an은 active-low 이므로 선택된 자리만 0으로 만듦
assign an[0] = (digit_select != 2'd0);
assign an[1] = (digit_select != 2'd1);
assign an[2] = (digit_select != 2'd2);
assign an[3] = (digit_select != 2'd3);
```

### `timer_fsm_sv.sv` - 상태 전이의 핵심
```systemverilog
// RUNNING 중 stop 버튼 판정
STATE_RUNNING:
    if (stop && !start) begin
        if (timer_carry)              // 목표 지점(게이지满)에서 멈춤
            state <= STATE_BLINKING;  // 성공
        else
            state <= STATE_FAIL;      // 너무 빨리 멈춤
    end else if (strobe && timer_carry) begin
        state <= STATE_FAIL;          // 시간 초과(너무 늦음)
    end
```

## 시뮬레이션으로 따라하기

Vivado에서 `sim/`의 TB를 Simulation Sources에 추가하고 Top을 선택해 실행합니다.

### 추천 순서
1. `top_sim_pass_tb.v` : 성공 케이스 파형 확인
2. `top_sim_tb.v` : 너무 빨리 stop하는 실패 케이스 확인
3. `real_time_sim_tb.v` : 실제 타이밍 파라미터에 가까운 동작 감각 익히기

### 시뮬레이션이 빠른 이유
TB에서 `top` 모듈 파라미터를 줄여서 사용합니다.
- `clk_freq`를 낮춤 (예: 1000, 10000)
- `button_noise_period`를 1로 줄임

덕분에 긴 실제 시간(초 단위)을 기다리지 않고도 상태 전이를 확인할 수 있습니다.

## 보드에서 실행해 보기

1. `src/`의 모든 `.v`, `.sv` 파일 추가
2. `constr/basys3_stopwatch.xdc` 추가
3. Top = `top` 확인
4. Bitstream 생성 후 다운로드
5. 동작 확인
- `BTNR`: Start
- `BTNL`: Stop
- `BTND`: Reset

## 자주 보는 포인트 (디버깅)
- **카운트가 너무 빠름/느림**: `clk_freq` 파라미터와 XDC 클럭(100MHz) 확인
- **버튼이 여러 번 눌림**: `debouncer` 연결 여부, `noise_period` 확인
- **7세그먼트가 이상함**: `an` active-low, `seg` active-low, `digit_select` 순환 확인
- **FSM이 기대와 다름**: `timer_fsm_sv.sv`가 top에서 사용되는지 확인 (`timer_fsm.v`와 혼동 주의)

## 확장 실습 아이디어
- 성공 조건(목표 시간)을 스위치로 조절하기
- 최고 기록(최소 반응 시간) 저장 기능 추가
- FAIL/BLINKING 상태에서 LED 패턴을 다르게 디자인하기
- `timer_fsm.v`(Verilog)와 `timer_fsm_sv.sv`(SystemVerilog) 비교 정리하기
