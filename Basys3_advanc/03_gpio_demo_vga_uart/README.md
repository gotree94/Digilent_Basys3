# 03. GPIO Demo (VGA + UART + PS/2 Mouse 통합)

Basys3의 여러 주변장치를 한 번에 사용하는 Digilent 데모 프로젝트(`Basys-3-GPIO`)를 학습용으로 정리한 자료입니다.  
LED, 버튼, 7세그먼트, UART, VGA, USB-HID(마우스)를 하나의 탑 모듈에서 통합합니다.

## 프로젝트 목표
- 스위치/버튼/LED/7세그먼트 같은 기본 GPIO를 통합 제어한다.
- 버튼 입력을 디바운싱하고 이벤트를 검출한다.
- UART TX로 문자열 메시지를 전송한다.
- VGA 타이밍을 생성해 화면 테스트 패턴을 출력한다.
- PS/2 마우스 입력을 받아 화면에 커서를 표시한다.

## 사용 주변장치
- `SW[15:0]`, `LED[15:0]`
- `BTN[4:0]` (BTNU/BTNL/BTNR/BTND/BTNC)
- `7-Segment` (`SSEG_CA`, `SSEG_AN`)
- `UART_TXD` (USB-UART)
- `VGA` (`VGA_RED/GREEN/BLUE/HS/VS`)
- `PS2_CLK`, `PS2_DATA` (USB-HID, 마우스)

## 파일 구성 (`src/`)
- `GPIO_Demo.vhd` : 최상위 통합 모듈
- `debouncer.vhd` : 버튼 디바운서
- `UART_TX_CTRL.vhd` : UART 송신기 (9600bps)
- `vga_ctrl.vhd` : VGA 컨트롤러(타이밍 + 마우스 오버레이)
- `clk_wiz_0.vhd`, `clk_wiz_0_clk_wiz.vhd` : 100MHz → 108MHz 픽셀클럭 생성(Clocking Wizard 래퍼)
- `MouseCtl.vhd` : PS/2 마우스 제어기
- `Ps2Interface.vhd` : PS/2 물리 인터페이스
- `MouseDisplay.vhd` : 마우스 커서 픽셀 생성

## 전체 기능 요약

### 1) LED 제어
- 기본적으로 `LED <= SW`
- `BTN(4)`(중앙 버튼, 코드상 reset 용도로 사용)가 눌리면 LED를 모두 끔

### 2) 7세그먼트 카운터
- 내부 카운터가 주기적으로 값을 증가시켜 0~9를 반복 표시
- 중앙 버튼 누르면 카운터 리셋
- 버튼 방향에 따라 일부 자리(anode) 블랭킹

### 3) UART 메시지 출력
- 보드 시작/리셋 후 Welcome 문자열 전송
- 방향 버튼 누름 감지 시 Button press 문자열 전송
- UART 상태머신(`UART_STATE_TYPE`)으로 전송 흐름 제어

### 4) VGA + 마우스
- `vga_ctrl`이 VGA 타이밍 생성
- `MouseCtl`이 마우스 좌표/버튼 상태 제공
- `MouseDisplay`가 커서를 그려서 VGA 색상 출력에 오버레이

## 핵심 코드 해설

### `GPIO_Demo.vhd` - LED 스위치 연결
```vhdl
-- 중앙 버튼(BTN(4))을 누르면 LED를 끄고,
-- 아니면 스위치 값을 LED에 그대로 출력
with BTN(4) select
    LED <= SW                      when '0',
           "0000000000000000"      when others;
```

### `GPIO_Demo.vhd` - 7세그먼트 주기 카운터
```vhdl
-- 100,000,000 클럭(= 1초)에 도달하면 카운터 리셋
-- BTN(4) 누름 시에도 즉시 리셋
timer_counter_process : process (CLK)
begin
    if (rising_edge(CLK)) then
        if ((tmrCntr = TMR_CNTR_MAX) or (BTN(4) = '1')) then
            tmrCntr <= (others => '0');
        else
            tmrCntr <= tmrCntr + 1;
        end if;
    end if;
end process;
```

### `GPIO_Demo.vhd` - 버튼 디바운스 + 에지 검출
```vhdl
-- 디바운스된 신호(btnDeBnc)를 1클럭 지연(btnReg)시켜 상승엣지 검출
btn_reg_process : process (CLK)
begin
    if (rising_edge(CLK)) then
        btnReg <= btnDeBnc(3 downto 0);
    end if;
end process;

btnDetect <= '1' when ((btnReg(0)='0' and btnDeBnc(0)='1') or
                       (btnReg(1)='0' and btnDeBnc(1)='1') or
                       (btnReg(2)='0' and btnDeBnc(2)='1') or
                       (btnReg(3)='0' and btnDeBnc(3)='1')) else '0';
```

### `GPIO_Demo.vhd` - UART 상태머신 (전송 제어)
```vhdl
-- UART 문자열 전송은 상태머신으로 제어
-- LD_INIT_STR : 초기 환영 문자열 로드
-- SEND_CHAR   : 1바이트 전송 트리거
-- WAIT_RDY    : UART_TX_CTRL의 READY를 기다림
-- WAIT_BTN    : 버튼 입력 대기
-- LD_BTN_STR  : 버튼 메시지 로드
case uartState is
    when LD_INIT_STR =>
        uartState <= SEND_CHAR;
    when SEND_CHAR =>
        uartState <= RDY_LOW;
    when RDY_LOW =>
        uartState <= WAIT_RDY;
    when WAIT_RDY =>
        if (uartRdy = '1') then
            if (strEnd = strIndex) then
                uartState <= WAIT_BTN;
            else
                uartState <= SEND_CHAR;
            end if;
        end if;
    ...
end case;
```

### `UART_TX_CTRL.vhd` - 9600bps UART 송신 타이밍
```vhdl
-- 100MHz 기준 9600bps 비트 타이머
-- 100,000,000 / 9600 - 1 = 10416
constant BIT_TMR_MAX : std_logic_vector(13 downto 0) := "10100010110000";

-- 전송 프레임: Start(0) + Data(8bit, LSB first) + Stop(1)
if (SEND = '1') then
    txData <= '1' & DATA & '0';
end if;
```

### `vga_ctrl.vhd` - VGA와 마우스 오버레이
```vhdl
-- 108MHz 픽셀 클럭 생성 (VGA 타이밍용)
clk_wiz_0_inst : clk_wiz_0
port map (
    clk_in1  => CLK_I,
    clk_out1 => pxl_clk
);

-- 마우스 커서 표시를 색상 신호에 오버레이
vga_red   <= mouse_cursor_red   when enable_mouse_display = '1' else red_out;
vga_green <= mouse_cursor_green when enable_mouse_display = '1' else green_out;
vga_blue  <= mouse_cursor_blue  when enable_mouse_display = '1' else blue_out;
```

## 따라하기 실습 (Vivado)

1. `src/*.vhd` 전체 추가
2. `constr/basys3_gpio_demo.xdc` 추가
3. Top 모듈을 `GPIO_demo`로 설정
4. (중요) 이 프로젝트는 VHDL + Xilinx Clocking Wizard 래퍼를 포함하므로, Vivado 버전에 따라 IP 재생성이 필요할 수 있음
5. Bitstream 생성 후 보드에서 테스트

## 보드에서 확인할 것
- 스위치를 움직이면 LED가 따라옴
- 중앙 버튼을 누르면 LED/7세그먼트가 리셋/블랭킹 동작
- UART 터미널(9600 8N1)에 환영 메시지 및 버튼 메시지 출력
- VGA 모니터에 패턴 표시, 마우스 연결 시 커서 이동

## 학습 포인트 / 주의사항
- 이 예제는 **통합 데모**라서 코드 양이 많습니다. 한 번에 다 이해하려고 하지 말고 블록 단위로 나눠 보세요.
  1. GPIO(LED/7SEG)만 보기
  2. UART만 보기
  3. VGA/Mouse만 보기
- `MouseCtl`, `Ps2Interface`는 재사용 가능한 복잡한 모듈이므로, 먼저 포트/역할을 이해하고 내부 FSM은 나중에 파고드는 방식이 좋습니다.
- 원본에는 시뮬레이션 TB가 없고, VGA/PS2/UART를 동시에 시뮬레이션하기는 무겁습니다. 기능별로 분리 테스트하는 것을 권장합니다.

## 확장 실습 아이디어
- UART 수신(RX) 기능을 추가해 PC 명령으로 LED 패턴 제어
- 7세그먼트 표시 모드를 스위치로 변경(카운터/스위치값/HEX 등)
- VGA 화면에 버튼 상태/마우스 좌표를 텍스트로 표시
- 마우스 클릭 좌표를 UART로 출력
