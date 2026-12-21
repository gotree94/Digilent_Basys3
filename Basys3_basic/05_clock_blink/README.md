# 05. 클럭 분주 & LED 블링크

## 학습 목표
- 100 MHz 시스템 클럭을 분주하여 느린 주기의 신호를 만드는 방법을 배운다.
- 카운터 기반 클럭 분주기(clock divider)의 원리를 이해한다.
- 순차 논리에서 리셋(reset)과 카운터를 구현한다.
- 파라미터(`parameter`)를 이용해 재사용 가능한 모듈을 작성한다.

## 사용 주변장치
- **시스템 클럭**: 100 MHz
- **푸시 버튼**: `BTNU` (리셋)
- **LED**: `LD0` (블링크), `LD7~LD1` (초 카운터 일부)

## 동작 원리
Basys3의 기본 클럭은 100 MHz(1초에 1억 번 진동)로 매우 빠릅니다. 사람이 눈으로 볼 수 있는 속도로 LED를 깜빡이려면 클럭을 나눠야 합니다.

- 1 Hz로 토글하려면 반주기마다 뒤집어야 하므로:
  - `HALF_PERIOD = 100,000,000 / (2 * 1) = 50,000,000` 클럭
- 카운터가 `HALF_PERIOD-1`에 도달하면 `blink` 신호를 반전하고 카운터를 0으로 리셋합니다.
- `blink`가 0→1로 바뀌는 시점(1초마다) `sec_counter`를 1 증가시켜 LED에 표시합니다.

## 소스 파일
- `src/clock_blink.v` : 클럭 분주 및 블링크 모듈
- `constr/basys3_05_clock_blink.xdc` : 클럭/버튼/LED 제약
- `sim/tb_clock_blink.v` : 빠른 확인을 위해 분주비를 축소한 테스트벤치

## 핵심 코드 설명
```verilog
localparam integer HALF_PERIOD = CLK_FREQ_HZ / (2 * BLINK_HZ);

always @(posedge clk) begin
    if (btnU) begin
        div_cnt <= 0;
        blink   <= 1'b0;
    end else if (div_cnt == HALF_PERIOD - 1) begin
        div_cnt <= 0;
        blink   <= ~blink;   // 반주기마다 반전
    end else begin
        div_cnt <= div_cnt + 1'b1;
    end
end
```

## 파라미터
| 파라미터 | 기본값 | 설명 |
|---|---:|---|
| `CLK_FREQ_HZ` | 100_000_000 | 입력 클럭 주파수 |
| `BLINK_HZ` | 1 | 블링크 주파수(Hz) |

## Vivado 실습 절차
1. 새 RTL 프로젝트 생성
2. `src/clock_blink.v`, `constr/basys3_05_clock_blink.xdc` 추가
3. `sim/tb_clock_blink.v`로 시뮬레이션 (파형에서 `blink` 토글 확인)
4. Bitstream 생성 후 보드 프로그래밍

## 보드에서 확인해 보기
- `LD0`이 약 1초 간격으로 켜졌다 꺼집니다.
- `BTNU`를 누르면 카운터와 블링크 상태가 초기화됩니다.

## 확장 실습
- `BLINK_HZ`를 2, 5, 10으로 바꿔 깜빡임 속도 변화를 확인해 보세요.
- 스위치로 속도를 선택하도록 확장해 보세요 (예: SW0=0이면 1Hz, SW0=1이면 4Hz).
- 8개 LED를 순차적으로 켜는 "러닝 라이트" 패턴으로 바꿔 보세요.
