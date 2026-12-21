# 02. 스위치 → LED 연결

## 학습 목표
- 입력 포트(`input`)와 출력 포트(`output`)를 함께 사용하는 방법을 익힌다.
- `assign` 문으로 입력을 출력에 직접 연결하는 조합 회로를 이해한다.
- Basys3의 슬라이드 스위치와 LED 핀 매핑을 확인한다.

## 사용 주변장치
- **슬라이드 스위치 16개**: `SW0` ~ `SW15`
- **LED 16개**: `LD0` ~ `LD15`

## 동작 원리
스위치의 상태를 그대로 LED에 전달하는 가장 기본적인 입출력 예제입니다.

- `SW0`을 올리면 `LD0`이 켜짐
- `SW15`를 올리면 `LD15`가 켜짐
- 나머지도 1:1로 동일하게 동작

이 회로는 **조합 논리**이므로 클럭이 필요 없고, 스위치를 바꾸는 즉시 LED가 반응합니다.

## 소스 파일
- `src/switch_to_led.v` : 스위치-LED 연결 모듈
- `constr/basys3_02_switch_to_led.xdc` : 스위치/LED 핀 제약 파일
- `sim/tb_switch_to_led.v` : 여러 입력 패턴을 검사하는 테스트벤치

## 핵심 코드 설명
```verilog
module switch_to_led (
    input  wire [15:0] sw,   // 16개 스위치 입력
    output wire [15:0] led   // 16개 LED 출력
);
    assign led = sw;         // 입력을 출력에 그대로 연결
endmodule
```
- `wire`는 물리적인 연결(선)을 표현하는 데이터 타입입니다.
- `[15:0]`은 16비트 벡터(버스) 선언입니다.

## Vivado 실습 절차
1. 새 RTL 프로젝트 생성
2. `src/switch_to_led.v` 추가
3. `constr/basys3_02_switch_to_led.xdc` 추가
4. (선택) `sim/tb_switch_to_led.v`로 시뮬레이션 실행
5. Bitstream 생성 후 보드 프로그래밍

## 예상 결과
- 각 스위치를 ON/OFF 하면 대응하는 LED가 동일하게 ON/OFF 됩니다.

## 확인 포인트 (시뮬레이션)
- 테스트벤치는 `0x0000, 0xFFFF, 0xAAAA, 0x5555` 등 다양한 패턴을 인가합니다.
- 모든 패턴에서 `led == sw`가 성립하면 PASS를 출력합니다.

## 확장 실습
- 상위 8개 LED는 스위치를 반전해서 표시해 보세요: `assign led[15:8] = ~sw[15:8];`
- 스위치를 좌우로 뒤집어 연결해 보세요: `assign led = {sw[0], sw[1], ..., sw[15]};`
