# 04. PS/2 Keyboard + UART (키보드 스캔코드 UART 출력)

Basys3의 USB-HID(PS/2 호환) 포트를 통해 키보드 입력을 받고, 키코드(스캔코드)를 HEX ASCII 문자열로 변환하여 UART로 PC에 전송하는 예제입니다.  
원본 Digilent `Basys-3-Keyboard` 데모를 학습용으로 정리했습니다.

## 프로젝트 목표
- PS/2 키보드의 클럭/데이터 신호를 수신한다.
- 키보드 스캔코드(메이크/브레이크 코드)를 16비트로 조합한다.
- 스캔코드를 사람이 읽을 수 있는 HEX 문자열(ASCII)로 변환한다.
- UART TX로 PC 터미널에 출력한다.

## 사용 주변장치
- `clk` : 100MHz 시스템 클럭
- `PS2Clk`, `PS2Data` : Basys3 USB-HID(PS/2) 인터페이스
- `tx` : USB-UART TX (PC 터미널로 출력)

## 파일 구성
- `src/top.v` : 최상위 모듈 (수신 → 변환 → UART 전송 연결)
- `src/PS2Receiver.v` : PS/2 프레임 수신 및 키코드 조합
- `src/debouncer.v` : PS2 클럭/데이터 디바운싱
- `src/bin2ascii.v` : 4비트(니블) 값을 ASCII HEX 문자로 변환
- `src/uart_buf_con.v` : UART 전송 버퍼/문자 순서 제어
- `src/uart_tx.v` : UART 직렬 송신기 (9600bps 기본 설정)
- `constr/basys3_keyboard.xdc` : 핀 제약 파일
- `sim/tb_uart_tx.v` : UART TX 단독 테스트벤치(학습용 추가)
- `sim/tb_ps2receiver.v` : PS/2 수신기 기본 테스트벤치(학습용 추가)

> 참고: 원본 프로젝트에는 별도 시뮬레이션 TB가 포함되어 있지 않아, 학습 편의를 위해 간단한 TB 2개를 추가했습니다.

## 전체 동작 흐름

1. `top.v`가 100MHz를 2분주하여 `CLK50MHZ` 생성
2. `PS2Receiver`가 PS/2 신호를 샘플링하여 키코드 바이트를 수신
3. 새 키 이벤트가 감지되면 `bin2ascii`가 키코드를 HEX ASCII로 변환
4. `uart_buf_con`이 전송할 문자 순서/개수(줄바꿈 포함)를 제어
5. `uart_tx`가 1바이트씩 UART 포맷으로 PC에 전송

## PS/2 프로토콜 핵심 (이 예제 기준)

PS/2 키보드는 데이터 전송 시 보통 11비트 프레임을 사용합니다.
- 1 start bit (0)
- 8 data bits (LSB first)
- 1 parity bit
- 1 stop bit (1)

이 프로젝트의 `PS2Receiver`는 `kclkf`(디바운스된 PS/2 클럭)의 **negedge**에서 데이터를 샘플링합니다.

또한 키보드는 보통
- 키 누름(Make): 1바이트 코드 (예: `1C` = 'A')
- 키 뗌(Break): `F0` + 키코드
- 확장키: `E0` + ...

형태를 보내므로, 2바이트 조합(`{dataprev, datacur}`)을 사용해 상태를 판단합니다.

## 핵심 코드 해설

### `top.v` - 50MHz 생성 및 모듈 연결
```verilog
// 100MHz 입력 클럭을 2분주하여 50MHz 생성
// PS2Receiver 샘플링/디바운서 기준 클럭으로 사용
always @(posedge(clk)) begin
    CLK50MHZ <= ~CLK50MHZ;
end

// PS/2 수신기: 키코드(16비트)와 새 데이터 플래그(flag) 출력
PS2Receiver uut (
    .clk(CLK50MHZ),
    .kclk(PS2Clk),
    .kdata(PS2Data),
    .keycode(keycode),
    .oflag(flag)
);
```

### `top.v` - 키코드 이벤트 판정
```verilog
// keycode[7:0]   = 최근 수신 바이트
// keycode[15:8]  = 이전 수신 바이트
always @(keycode)
    if (keycode[7:0] == 8'hf0) begin
        // Break 코드 시작(F0): 아직 출력하지 않음
        cn <= 1'b0;
        bcount <= 3'd0;
    end else if (keycode[15:8] == 8'hf0) begin
        // F0 다음 바이트(키 릴리즈 코드)인 경우 출력
        cn <= keycode != keycodev;
        bcount <= 3'd5;
    end else begin
        // 일반 Make 코드인 경우 출력
        cn <= keycode[7:0] != keycodev[7:0] || keycodev[15:8] == 8'hf0;
        bcount <= 3'd2;
    end
```

### `PS2Receiver.v` - PS/2 비트 수집
```verilog
// 디바운싱된 PS/2 클럭 하강엣지에서 데이터 샘플링
always @(negedge(kclkf)) begin
    case(cnt)
        0:; // Start bit (무시)
        1: datacur[0] <= kdataf;
        2: datacur[1] <= kdataf;
        3: datacur[2] <= kdataf;
        4: datacur[3] <= kdataf;
        5: datacur[4] <= kdataf;
        6: datacur[5] <= kdataf;
        7: datacur[6] <= kdataf;
        8: datacur[7] <= kdataf;  // 8비트 데이터 수집 완료
        9: flag <= 1'b1;         // 패리티 비트 시점에 플래그
        10: flag <= 1'b0;        // 스톱 비트 이후 종료
    endcase

    if (cnt <= 9) cnt <= cnt + 1;
    else if (cnt == 10) cnt <= 0;
end
```

### `PS2Receiver.v` - 2바이트 키코드 조합
```verilog
// flag의 상승 시점에만 1회 유효 데이터로 처리
always @(posedge clk) begin
    if (flag == 1'b1 && pflag == 1'b0) begin
        keycode <= {dataprev, datacur}; // [15:8]=이전, [7:0]=현재
        oflag   <= 1'b1;                // top에 "새 키코드" 알림
        dataprev <= datacur;
    end else
        oflag <= 1'b0;
    pflag <= flag;
end
```

### `bin2ascii.v` - HEX 문자 변환
```verilog
// 4비트(니블) 하나를 ASCII 문자 1개로 변환
// 0~9  -> '0'~'9' (ASCII 48 + n)
// A~F  -> 'A'~'F' (ASCII 55 + n)
generate for (i = 0; i < NBYTES*2; i = i + 1)
    always @(I)
        if (I[4*i+3:4*i] >= 4'h0 && I[4*i+3:4*i] <= 4'h9)
            O[8*i+7:8*i] = 8'd48 + I[4*i+3:4*i];
        else
            O[8*i+7:8*i] = 8'd55 + I[4*i+3:4*i];
endgenerate
```

### `uart_tx.v` - UART 프레임 송신 (9600bps)
```verilog
// CD_MAX = 10416 은 100MHz / 9600bps - 1 에 해당 (분주비)
// shift 레지스터에 {Stop, Data[7:0], Start} 형태를 넣고 LSB부터 전송
if (running == 1'b0) begin
    shift    <= {2'b11, tbus, 1'b0}; // idle/stop + data + start bit
    running  <= start;
    cd_count <= 'b0;
    count    <= 'b0;
end else if (cd_count == CD_MAX) begin
    shift    <= {1'b1, shift[10:1]}; // 우측 시프트, 상위는 idle(1)
    ...
end
```

## PC에서 확인하는 방법 (UART 터미널)

1. Basys3 프로그래밍 후 USB-UART 연결
2. 터미널 프로그램(PuTTY, Tera Term 등) 실행
3. 포트 설정:
   - Baud rate: **9600**
   - Data bits: 8
   - Parity: None
   - Stop bits: 1
4. 키보드를 누르거나 떼면 HEX 코드가 출력되는지 확인

## Vivado에서 따라하기

1. `src/*.v` 추가
2. `constr/basys3_keyboard.xdc` 추가
3. Top = `top` 확인
4. (선택) `sim/tb_uart_tx.v`, `sim/tb_ps2receiver.v`로 개별 모듈 시뮬레이션
5. Bitstream 생성 후 보드에서 테스트

## 디버깅 포인트
- **문자가 안 나옴**: UART 포트/보드레이트(9600) 확인
- **키코드가 이상함**: PS2 클럭/데이터 핀 제약(XDC)과 디바운서 동작 확인
- **같은 키가 중복 출력**: `cn` 조건과 `keycodev` 갱신 로직 파형 확인
- **Shift/Ctrl 같은 확장키 처리**: E0/F0 시퀀스 처리 로직 확장 필요

## 확장 실습 아이디어
- 키코드를 실제 ASCII 문자로 매핑하는 테이블 추가
- 대문자/소문자(Shift 상태) 처리
- VGA/7세그먼트에 최근 키코드 표시
- FIFO를 추가해 UART 전송이 밀릴 때 데이터 손실 방지
