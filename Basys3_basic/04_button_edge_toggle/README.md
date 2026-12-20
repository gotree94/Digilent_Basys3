# 04. 버튼 에지 검출 토글 (디바운스 포함)

## 학습 목표
- 순차 논리(Sequential Logic)와 `always @(posedge clk)`를 이해한다.
- 비동기 입력(버튼)을 2-FF 동기화기로 안전하게 처리하는 방법을 배운다.
- 디바운스(Debounce) 회로의 원리를 이해하고 구현한다.
- 상승 에지(Rising Edge) 검출로 1클럭 펄스를 만드는 방법을 익힌다.
- 버튼 한 번 누를 때마다 LED가 토글되도록 만든다.

## 사용 주변장치
- **시스템 클럭**: 100 MHz
- **푸시 버튼**: `BTNC`(토글 입력), `BTNU`(리셋)
- **LED**: LD0(토글 결과) + 디버그용 LD1~LD4

## 동작 원리
버튼은 기계적 접점이라 누를 때/뗄 때 짧은 시간 동안 값이 튀는 **바운싱(bouncing)** 현상이 발생합니다. 이를 그대로 쓰면 한 번 눌러도 여러 번 토글될 수 있습니다.

이 예제는 아래 4단계를 거칩니다.

1. **2-FF 동기화**: 비동기 버튼 신호를 클럭 도메인에 안전하게 맞춤 (메타안정성 완화)
2. **디바운스**: 입력이 일정 시간(기본 20ms) 동안 안정적으로 유지될 때만 상태 변경
3. **에지 검출**: 디바운스된 신호의 이전 값과 현재 값을 비교해 상승 에지에서 1클럭 펄스 생성
4. **토글**: 펄스가 발생할 때마다 LED 상태 반전

## 소스 파일
- `src/button_edge_toggle.v` : 동기화/디바운스/에지검출/토글 모듈
- `constr/basys3_04_button_edge_toggle.xdc` : 클럭/버튼/LED 제약
- `sim/tb_button_edge_toggle.v` : 빠른 시뮬레이션을 위해 파라미터를 축소한 테스트벤치

## 핵심 코드 설명
```verilog
// 2-FF synchronizer
always @(posedge clk) begin
    sync_0 <= btnC;
    sync_1 <= sync_0;
end

// Rising edge detection (1-cycle pulse)
wire btn_rise = btn_debounced & ~btn_debounced_d;
```
- `btn_debounced`가 0→1로 바뀌는 순간에만 `btn_rise`가 1클럭 동안 1이 됩니다.

## 파라미터
| 파라미터 | 기본값 | 설명 |
|---|---:|---|
| `CLK_FREQ_HZ` | 100_000_000 | 시스템 클럭 주파수 |
| `DEBOUNCE_MS` | 20 | 디바운스 안정화 시간(ms) |

## Vivado 실습 절차
1. 새 RTL 프로젝트 생성
2. `src/button_edge_toggle.v`, `constr/basys3_04_button_edge_toggle.xdc` 추가
3. `sim/tb_button_edge_toggle.v`로 시뮬레이션 (파라미터 축소로 빠르게 확인)
4. Bitstream 생성 후 보드 프로그래밍

## 보드에서 확인해 보기
- `BTNC`를 누를 때마다 `LD0`이 ON/OFF 토글됩니다.
- `LD1`은 버튼 원시 입력, `LD2`는 동기화된 입력, `LD3`은 디바운스된 입력을 보여줍니다.
- `BTNU`를 누르면 리셋되어 `LD0`이 꺼집니다.

## 확장 실습
- `BTND`를 추가해 두 번째 LED를 독립적으로 토글해 보세요.
- 디바운스 시간을 5ms/50ms로 바꿔 체감 차이를 확인해 보세요.
- 롱프레스(길게 누르기) 감지 기능을 추가해 보세요.
