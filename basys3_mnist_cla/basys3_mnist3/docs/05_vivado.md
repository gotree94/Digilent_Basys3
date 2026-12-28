# 05. Vivado 2022.2 Block Design

## 1. 프로젝트
1. Create Project → RTL Project, part `xc7a35tcpg236-1` (Basys3 보드 파일 대신 파트 선택을 기준으로 설명)
2. **Tools → Settings → IP → Repository → +** : HLS 의 `impl/ip` 폴더 추가
   * C:\Users\user\AppData\Roaming\Xilinx\Vitis\hls_mnist\solution1\impl\ip
3. **Create Block Design**, 이름 `system`

## 2. MicroBlaze
1. **Add IP(+) → MicroBlaze**
2. 상단 **Run Block Automation**

| 항목 | 값 | 이유 |
|---|---|---|
| Local Memory | 64KB | 코드 + SW 추론용 가중치(약 25KB) |
| Cache | None | 외부 DDR 없음 |
| Debug Module | Debug Only | 다운로드·디버그 |
| Peripheral AXI Port | Enabled | 주변장치 연결 |
| Interrupt Controller | 해제 | 폴링 방식 |
| Clock Connection | New Clocking Wizard (100 MHz) | |

3. (선택) MicroBlaze 더블클릭 → Barrel Shifter, 64-bit Multiplier 사용. SW 추론 속도가 달라집니다.

## 3. 클럭과 리셋
1. Clocking Wizard: 입력 100MHz, 출력 100MHz, Reset Type **Active High**, Board 인터페이스는 Custom
2. `clk_in1` 우클릭 → Make External → 포트 이름 **clk100**
3. 빈 곳 우클릭 → Create Port → 이름 **btnC**, Input, Type **Reset**, Polarity **Active High**
4. btnC 를 clk_wiz 의 `reset` 과 Processor System Reset 의 `ext_reset_in` 에 연결
5. Processor System Reset 더블클릭 → External Reset 이 **Active High** 인지 확인
   (반대면 CPU 가 계속 리셋 상태가 됩니다)
6. clk_wiz `locked` → rst `dcm_locked` 연결 확인

## 4. 주변장치 (Add IP)
| IP | 설정 |
|---|---|
| AXI Uartlite | Baud **115200**, 8 bit, no parity |
| AXI GPIO | All Outputs, Width **16** |
| AXI Timer | 기본값 (사이클 측정) |
| Mnist_ip | 인스턴스 이름 `mnist_ip_0` 유지 |

**Run Connection Automation** 에서 각 IP 의 `S_AXI`(mnist_ip 는 `s_axi_control`)를 MicroBlaze 에 연결합니다.

외부 포트:
- Uartlite 의 `UART` → Make External → 인터페이스 이름 **uart** (핀: uart_rxd, uart_txd)
- GPIO 의 `GPIO` → Make External → 인터페이스 이름 **led** (핀: led_tri_o[15:0])

## 5. 마무리
7세그먼트를 사용하면 **6절을 먼저** 진행한 뒤 이 순서를 따릅니다.

1. **Address Editor** : 모든 주변장치에 주소가 있는지 확인
2. **Validate Design (F6)**
3. Sources 에서 system.bd 우클릭 → **Create HDL Wrapper**
4. **Add Sources → Constraints** : `vivado/basys3.xdc`
5. 래퍼의 포트 이름이 XDC 와 같은지 확인: `clk100, btnC, uart_rxd, uart_txd, led_tri_o`
6. **Generate Bitstream**
7. 확인: Timing Summary 의 **WNS ≥ 0**, Utilization 의 LUT / BRAM / DSP 가 100% 이하
8. **File → Export → Export Hardware → Include bitstream** → `system_wrapper.xsa`

## 6. 7세그먼트 IP (axi_sevenseg) 추가
기존에 만든 `axi_sevenseg.v` 를 프로젝트에 추가해 사용합니다(이 배포본에는 포함하지 않음).

| 오프셋 | 레지스터 | 내용 |
|---|---|---|
| 0x0 | DATA | [15:0] 16진수 4자리 |
| 0x4 | CTRL | [3:0] 자리 켜기, [7:4] 소수점 켜기 |

1. `s_axi` 를 MicroBlaze 에 연결
2. `seg`, `an`, `dp` 를 Make External, 포트 이름도 `seg`, `an`, `dp`
3. 7세그 핀이 XDC 에 없을 때만 `vivado/basys3_sevenseg.xdc` 추가
4. Address Editor 예: `axi_sevenseg_0` = `0x44A0_0000`

GPIO 를 여러 개 쓰는 경우, `main_mb.c` 는 **`axi_gpio_0` 를 16비트 LED** 로 가정합니다.
스위치·버튼용 GPIO 를 쓰면 그 핀도 XDC 에 있어야 하며, BTNC 를 리셋과 버튼 입력에 동시에 지정하면 안 됩니다.
