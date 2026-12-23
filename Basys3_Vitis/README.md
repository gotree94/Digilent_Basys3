# Basys3 + Xilinx Vitis 2022.2 소프트웨어 제어 프로젝트

이 폴더는 **Digilent Basys3** 보드에서 **MicroBlaze 소프트 프로세서 + AXI 주변장치 + Vitis 2022.2 펌웨어**로 주변장치를 제어하는 예제 프로젝트 패키지입니다.

요청사항에 맞게 다음을 반영했습니다.

- `C:\Users\Administrator\Desktop\Basys3_advanc`에 정리된 주변장치용 Verilog 코드 중 **7세그먼트 디코더(`seven_segment_decoder.v`)를 재사용**
- 재사용한 Verilog를 **AXI4-Lite 커스텀 IP**로 감싸서 MicroBlaze가 레지스터로 제어
- **최종 주변장치 제어는 Vitis 펌웨어(`main.c`)에서 수행**
- Vivado 2022.2 / Vitis 2022.2 기준 작업 절차를 상세 Markdown으로 정리

---

## 1. 프로젝트 목표

Basys3의 주변장치(LED, 스위치, 버튼, 7세그먼트)를 하드웨어만으로 고정 동작시키지 않고, **소프트웨어(펌웨어)가 동작 모드와 출력값을 결정**하도록 구성합니다.

### 최종 동작 (펌웨어 기준)
- `SWITCH` 모드: 스위치 값을 LED와 7세그먼트(HEX)에 표시
- `COUNTER` 모드: 펌웨어 카운터 값을 7세그먼트에 표시, LED는 패턴/카운터 표시
- `MANUAL` 모드: 버튼으로 수동 증가/감소한 값을 LED/7세그먼트에 표시
- `BTN` 입력으로 모드 전환/리셋/반전 수행
- UART로 상태 로그 출력

---

## 2. 사용 환경

- **Board**: Digilent Basys3 (XC7A35T-CPG236-1)
- **Vivado**: 2022.2
- **Vitis**: 2022.2
- **Processor**: MicroBlaze (soft processor)
- **OS/BSP**: Standalone
- **통신**: USB-UART (AXI Uartlite), 9600 baud

> 주의: 이 폴더는 소스/문서/설계 패키지입니다. 이 환경에서는 Vivado/Vitis를 실제 실행해서 비트스트림 빌드를 수행하지 않았으므로, 아래 절차대로 사용자가 Vivado/Vitis에서 생성/빌드해야 합니다.

---

## 3. 폴더 구조

```text
Basys3_Vitis/
├── README.md
├── docs/
│   ├── Vivado_Vitis_Basys3_Project_Guide.md      # 상세 제작 절차 (핵심)
│   └── Register_Map_and_Firmware.md              # 레지스터맵/펌웨어 설명
├── hw/
│   ├── rtl/
│   │   └── seven_segment_decoder.v               # Basys3_advanc에서 재사용한 디코더
│   ├── ip_repo/
│   │   └── axi_sevenseg_1.0/
│   │       └── hdl/
│   │           ├── axi_sevenseg_v1_0.v           # AXI4-Lite 7세그먼트 IP 탑
│   │           ├── axi_sevenseg_v1_0_S00_AXI.v   # AXI 레지스터/버스 인터페이스
│   │           └── seven_segment_decoder.v       # 재사용 디코더(패키징용 복사본)
│   └── constr/
│       └── basys3_microblaze.xdc                 # 7세그먼트 핀 제약 (보드 자동연결 보완)
└── sw/
    └── app/
        └── src/
            └── main.c                            # Vitis 펌웨어 (최종 제어 로직)
```

---

## 4. Basys3_advanc 코드 재사용 내역

### 재사용한 원본 코드
- 원본: `C:\Users\Administrator\Desktop\Basys3_advanc\01_stopwatch_reaction_game\src\seven_segment_decoder.v`
- 용도: 4비트 HEX 값을 Basys3 7세그먼트 cathode 패턴(active-low)으로 변환

### 재사용 방식
1. `seven_segment_decoder.v`를 그대로 복사/사용
2. `axi_sevenseg_v1_0.v` 내부에서 이 디코더를 인스턴스화
3. AXI 레지스터(펌웨어가 write)로 받은 숫자값을 하드웨어 스캔 로직이 표시
4. 즉, **표시 타이밍(스캔)은 하드웨어**, **무엇을 표시할지(모드/값)는 펌웨어**가 담당

이 구조는 교육적으로도 좋습니다.
- 하드웨어: 타이밍/디코딩/핀 제어
- 소프트웨어: 애플리케이션 로직/모드 제어/UI 정책

---

## 5. 시스템 아키텍처 (권장)

```text
                        +----------------------+
                        |      MicroBlaze      |
                        |  (Vitis Firmware)    |
                        +----------+-----------+
                                   | AXI4-Lite
        ---------------------------------------------------------------
        |                 |                    |                     |
+---------------+ +---------------+    +---------------+    +-------------------+
| AXI GPIO LEDs | | AXI GPIO IN   |    | AXI UARTLITE  |    | Custom AXI7SEG IP |
| 16-bit output | | CH1: SW(16)   |    | USB-UART      |    | (reused decoder)  |
|               | | CH2: BTN(5)   |    | 9600 baud     |    | seg/an/dp outputs |
+-------+-------+ +-------+-------+    +-------+-------+    +---------+---------+
        |                 |                    |                      |
      LEDs             SW/BTN                  PC TTY              7-Segment
```

---

## 6. 빠른 시작 (요약)

1. **Vivado 2022.2**에서 Basys3용 MicroBlaze Block Design 생성
2. AXI GPIO(LED), AXI GPIO(SW/BTN), AXI Uartlite 추가
3. `hw/ip_repo/axi_sevenseg_1.0`를 IP Repository로 추가하고 커스텀 7세그 IP 배치
4. `seg/an/dp` 외부 포트 연결 + `hw/constr/basys3_microblaze.xdc` 적용
5. Bitstream 생성 후 **Export Hardware (Include bitstream)** → `.xsa` 생성
6. **Vitis 2022.2**에서 `.xsa` 기반 Platform 생성
7. Application 프로젝트 생성 후 `sw/app/src/main.c` 내용으로 교체
8. Build → Program FPGA → Run

자세한 단계는 아래 문서를 따라가면 됩니다.

- `docs/Vivado_Vitis_Basys3_Project_Guide.md` (상세 단계)
- `docs/Register_Map_and_Firmware.md` (레지스터/코드 설명)

---

## 7. 펌웨어 제어 방식 (핵심)

펌웨어(`main.c`)는 주기적으로(50ms) 아래를 수행합니다.

1. 스위치/버튼 입력 읽기 (`XGpio_DiscreteRead`)
2. 버튼 상승엣지로 모드 전환/명령 처리
3. 모드에 따라 LED 출력값 계산 (`XGpio_DiscreteWrite`)
4. 7세그먼트 표시값 계산 후 AXI 레지스터 write (`Xil_Out32`)
5. UART로 상태 로그 출력 (`xil_printf`)

즉, **하드웨어 IP는 제어 인터페이스를 제공**하고, 실제 동작 정책은 펌웨어가 결정합니다.

---

## 8. 참고/주의사항

- `Basys3_advanc`의 원본 코드는 교육용 데모 성격이 강하며, 본 프로젝트에서는 그중 7세그먼트 디코더를 **재사용 가능한 형태**로 분리해 AXI IP에 통합했습니다.
- `COUNTER` 모드의 속도는 펌웨어 루프(`usleep`) 기반이므로 정확한 실시간 타이머가 아니라 데모용입니다.
- 정밀 타이밍이 필요하면 `AXI Timer`를 추가해 인터럽트 기반으로 확장하는 것을 권장합니다.
- Vitis 프로젝트 생성 후 `xparameters.h`의 장치 ID/베이스주소 이름이 다를 수 있으므로 `main.c` 상단 매크로를 확인하세요.

---

## 9. 다음 확장 아이디어

- AXI Timer 추가: 버튼 디바운스/주기 제어를 타이머 인터럽트 기반으로 개선
- UART 명령 인터페이스 추가: PC에서 `mode=1`, `set=0x1234` 같은 명령 수신
- PWM IP 추가: LED 밝기 제어를 소프트웨어로 조절
- Stopwatch IP 추가: `Basys3_advanc`의 카운터/타이머 개념을 AXI 타이머 주변장치로 확장

## 10. AXI 이해하기

| 단계 | 동작 | 확인하는 AXI 개념 |
|---|---|---|
| [1] | 리셋 직후 `0x0`, `0x4` 읽기 | `aresetn` 초기값 (`DATA=0`, `CTRL=0x0F`), 읽기 채널 |
| [2] | `0x0`에 `0x89AB` 쓰기 (`wstrb=0011`) | AW/W 수락 → BVALID 응답 → `bresp=OKAY` |
| [3] | `0x4`에 `0xF0` 쓰기 (`wstrb=0001`) | 바이트 스트로브로 하위 1바이트만 기록 |
| [4] | `0x0` 하위 바이트만 `0xCD` 부분 쓰기 | **상위 바이트 `0x89` 보존** = `wstrb`의 의미 |
| [5] | `CTRL=0x1F` | digit0 + DP0 활성화, 실제 `an/dp/seg` 출력 확인 |
| [6] | 미매핑 `0x8` 읽기 | `default: s_axi_rdata <= 0` |
| [7] | 백투백 쓰기 | `bvalid=1`인 동안 `awready=wready=0` → 1사이클 대기(버블) 관찰 |
| [8] | AW/W + AR 동시 요청 | 쓰기/읽기 5채널 동시 활성(full-duplex), `BVALID`와 `RVALID` 동시 상승 |
| [9] | 최종 값 쓰고 스캔 관찰 | `sel=0→1→2→3`에 따라 `an`, `seg`, `dp`가 순환 |


```verilog
`timescale 1ns / 1ps
// ============================================================================
// AXI4-Lite 동작 이해를 위한 테스트벤치 (axi_sevenseg / Basys3)
//
// AXI4-Lite는 5개의 채널로 구성됩니다.
//   AW (Write Address)  : s_axi_awaddr, s_axi_awvalid, s_axi_awready
//   W  (Write Data)     : s_axi_wdata, s_axi_wstrb, s_axi_wvalid, s_axi_wready
//   B  (Write Response) : s_axi_bresp, s_axi_bvalid, s_axi_bready
//   AR (Read Address)   : s_axi_araddr, s_axi_arvalid, s_axi_arready
//   R  (Read Data)      : s_axi_rdata, s_axi_rresp, s_axi_rvalid, s_axi_rready
//
// 핵심 규칙:
//   VALID와 READY가 같은 클록 포지티브 엣지에서 모두 1일 때 1회 전송이 성공합니다.
//   AXI4-Lite에는 버스트가 없으므로 전송 1회 = 1워드(단일 beat)입니다.
//   wstrb[k] = 1인 바이트만 실제로 기록됩니다 (k=0 → wdata[7:0]).
//   bresp / rresp = 2'b00 → OKAY
// ============================================================================
module tb_axi_sevenseg;

    parameter integer CLK_PERIOD = 10;   // Basys3 = 100 MHz

    reg                 s_axi_aclk;
    reg                 s_axi_aresetn;

    reg  [15:0]         s_axi_awaddr;
    reg                 s_axi_awvalid;
    wire                s_axi_awready;
    reg  [31:0]         s_axi_wdata;
    reg  [3:0]          s_axi_wstrb;
    reg                 s_axi_wvalid;
    wire                s_axi_wready;
    wire [1:0]          s_axi_bresp;
    wire                s_axi_bvalid;
    reg                 s_axi_bready;

    reg  [15:0]         s_axi_araddr;
    reg                 s_axi_arvalid;
    wire                s_axi_arready;
    wire [31:0]         s_axi_rdata;
    wire [1:0]          s_axi_rresp;
    wire                s_axi_rvalid;
    reg                 s_axi_rready;

    wire [6:0]          seg;
    wire [3:0]          an;
    wire                dp;

    integer err_cnt = 0;

    // 100 MHz 클록
    initial s_axi_aclk = 1'b0;
    always #(CLK_PERIOD/2) s_axi_aclk = ~s_axi_aclk;

    // ---------------- DUT ----------------
    axi_sevenseg dut (
        .s_axi_aclk    (s_axi_aclk),
        .s_axi_aresetn (s_axi_aresetn),

        .s_axi_awaddr  (s_axi_awaddr),
        .s_axi_awvalid (s_axi_awvalid),
        .s_axi_awready (s_axi_awready),
        .s_axi_wdata   (s_axi_wdata),
        .s_axi_wstrb   (s_axi_wstrb),
        .s_axi_wvalid  (s_axi_wvalid),
        .s_axi_wready  (s_axi_wready),
        .s_axi_bresp   (s_axi_bresp),
        .s_axi_bvalid  (s_axi_bvalid),
        .s_axi_bready  (s_axi_bready),

        .s_axi_araddr  (s_axi_araddr),
        .s_axi_arvalid (s_axi_arvalid),
        .s_axi_arready (s_axi_arready),
        .s_axi_rdata   (s_axi_rdata),
        .s_axi_rresp   (s_axi_rresp),
        .s_axi_rvalid  (s_axi_rvalid),
        .s_axi_rready  (s_axi_rready),

        .seg           (seg),
        .an            (an),
        .dp            (dp)
    );

    // ------------------------------------------------------------------------
    // 프로토콜 모니터 : 핸드셰이크 성공 순간을 콘솔에 출력
    // (포지티브 엣지에서 NBA 반영 전 값을 읽으므로 ready/valid 관계가 정확히 보임)
    // ------------------------------------------------------------------------
    always @(posedge s_axi_aclk) begin
        if (s_axi_aresetn) begin
            if (s_axi_awvalid && s_axi_wvalid && s_axi_awready && s_axi_wready)
                $display("[%0t] AW/W HANDSHAKE  addr=0x%04h  wdata=0x%08h  strb=%b",
                         $time, s_axi_awaddr, s_axi_wdata, s_axi_wstrb);
            if (s_axi_bvalid && s_axi_bready)
                $display("[%0t] B  HANDSHAKE  BRESP=%b (OKAY)", $time, s_axi_bresp);
            if (s_axi_arvalid && s_axi_arready)
                $display("[%0t] AR HANDSHAKE  addr=0x%04h", $time, s_axi_araddr);
            if (s_axi_rvalid && s_axi_rready)
                $display("[%0t] R  HANDSHAKE  rdata=0x%08h  RRESP=%b (OKAY)",
                         $time, s_axi_rdata, s_axi_rresp);
        end
    end

    // 7세그먼트 스캔 전환 관찰
    // an/dp/seg는 sel보다 1 자리 주기 늦게 레지스터링되므로,
    // 실제로 켜진 자리를 an(active-low one-hot)에서 디코드해 표시합니다.
    integer scan_dig;
    always @(dut.an) begin
        #1;
        if (s_axi_aresetn) begin
            casez (dut.an)
                4'b1110: scan_dig = 0;
                4'b1101: scan_dig = 1;
                4'b1011: scan_dig = 2;
                4'b0111: scan_dig = 3;
                default: scan_dig = -1;
            endcase
            $display("[%0t] SCAN  digit=%0d  an=%b (active-low)  dp=%b  seg=%b (gfedcba, 0=ON)",
                     $time, scan_dig, dut.an, dut.dp, dut.seg);
        end
    end

    // ------------------------------------------------------------------------
    // AXI4-Lite 마스터 태스크 : 신호를 네거티브 엣지에서 바꾸고 엣지에서 대기
    // ------------------------------------------------------------------------
    task axi_write;
        input  [15:0] addr;
        input  [31:0] wdata;
        input  [3:0]  strb;
        begin
            @(negedge s_axi_aclk);
            s_axi_awaddr  = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata   = wdata;
            s_axi_wstrb   = strb;
            s_axi_wvalid  = 1'b1;
            s_axi_bready  = 1'b1;          // 응답을 받을 준비

            // AWVALID & WVALID & AWREADY & WREADY
            @(posedge s_axi_aclk);
            while (!(s_axi_awready && s_axi_wready)) @(posedge s_axi_aclk);

            @(negedge s_axi_aclk);
            s_axi_awvalid = 1'b0;
            s_axi_wvalid  = 1'b0;

            // BVALID & BREADY
            @(posedge s_axi_aclk);
            while (!s_axi_bvalid) @(posedge s_axi_aclk);
            if (s_axi_bresp !== 2'b00) begin
                $display("ERROR: BRESP = %b", s_axi_bresp);
                err_cnt = err_cnt + 1;
            end
            @(negedge s_axi_aclk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_read;
        input  [15:0] addr;
        output [31:0] rdata;
        begin
            @(negedge s_axi_aclk);
            s_axi_araddr  = addr;
            s_axi_arvalid = 1'b1;
            s_axi_rready  = 1'b0;

            // ARVALID & ARREADY
            @(posedge s_axi_aclk);
            while (!s_axi_arready) @(posedge s_axi_aclk);

            @(negedge s_axi_aclk);
            s_axi_arvalid = 1'b0;
            s_axi_rready  = 1'b1;          // 응답을 받을 준비

            // RVALID & RREADY
            @(posedge s_axi_aclk);
            while (!s_axi_rvalid) @(posedge s_axi_aclk);
            rdata = s_axi_rdata;
            if (s_axi_rresp !== 2'b00) begin
                $display("ERROR: RRESP = %b", s_axi_rresp);
                err_cnt = err_cnt + 1;
            end
            @(negedge s_axi_aclk);
            s_axi_rready = 1'b0;
        end
    endtask

    task check_read;
        input  [15:0] addr;
        input  [31:0] exp;
        reg    [31:0] got;
        begin
            axi_read(addr, got);
            if (got !== exp) begin
                $display("ERROR: read(0x%04h) expected 0x%08h, got 0x%08h", addr, exp, got);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS : read(0x%04h) = 0x%08h", addr, got);
            end
        end
    endtask

    // ------------------------------------------------------------------------
    // 시나리오
    // ------------------------------------------------------------------------
    initial begin
        s_axi_aresetn = 1'b0;
        s_axi_awaddr  = 0; s_axi_awvalid = 0;
        s_axi_wdata   = 0; s_axi_wstrb   = 0; s_axi_wvalid = 0;
        s_axi_bready  = 0;
        s_axi_araddr  = 0; s_axi_arvalid = 0;
        s_axi_rready  = 0;

        repeat (3) @(posedge s_axi_aclk);
        s_axi_aresetn = 1'b1;
        $display("\n===== AXI4-Lite 시뮬레이션 시작 (리셋 해제) =====\n");

        // [1] 리셋 후 초기값 : DATA = 0x0000, CTRL = 0x0F
        $display("-- [1] 리셋 직후 레지스터 읽기 --");
        check_read(16'h0, 32'h0000_0000);
        check_read(16'h4, 32'h0000_000F);

        // [2] 0x0 DATA 쓰기 (전체 2바이트)
        $display("\n-- [2] 0x0 DATA = 0x89AB 쓰기 (wstrb = 4'b0011) --");
        axi_write(16'h0, 32'h0000_89AB, 4'b0011);
        check_read(16'h0, 32'h0000_89AB);

        // [3] 0x4 CTRL 쓰기 : digit 전부 OFF, DP 전부 ON
        $display("\n-- [3] 0x4 CTRL = 0xF0 쓰기 (digit OFF, DP 전부 ON) --");
        axi_write(16'h4, 32'h0000_00F0, 4'b0001);
        check_read(16'h4, 32'h0000_00F0);

        // [4] wstrb 부분 쓰기 : 하위 바이트만 변경, 상위 바이트 보존
        $display("\n-- [4] 0x0 하위 바이트만 0xCD로 부분 쓰기 (wstrb = 4'b0001) --");
        axi_write(16'h0, 32'h0000_00CD, 4'b0001);
        check_read(16'h0, 32'h0000_89CD);   // 0x89 유지 확인

        // [5] 실제 표시 설정 : digit0 ON + digit0 DP ON
        $display("\n-- [5] 0x4 CTRL = 0x1F 쓰기 (digit0 ON, DP0 ON) --");
        axi_write(16'h4, 32'h0000_001F, 4'b0001);
        check_read(16'h4, 32'h0000_001F);

        // [6] 매핑되지 않은 주소 읽기 → 0
        $display("\n-- [6] 미매핑 주소 0x8 읽기 --");
        check_read(16'h8, 32'h0000_0000);

        // [7] 백투백 쓰기 : BVALID=1 동안 AWREADY/WREADY=0 이 되어 대기하는 모습
        $display("\n-- [7] 백투백 쓰기 (BRESP 대기로 인한 1사이클 공백 관찰) --");
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h0; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_1234; s_axi_wstrb = 4'b0011; s_axi_wvalid = 1'b1;
        s_axi_bready = 1'b1;
        @(posedge s_axi_aclk);                 // 1차 쓰기 수락
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h4; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_00FF; s_axi_wstrb = 4'b0001; s_axi_wvalid = 1'b1;
        #1;
        $display("[%0t] BACK2BACK 대기: BVALID=%b -> AWREADY=%b WREADY=%b",
                 $time, s_axi_bvalid, s_axi_awready, s_axi_wready);
        @(posedge s_axi_aclk);                 // BRESP 수락 → BVALID 클리어
        @(negedge s_axi_aclk); #1;
        $display("[%0t] BACK2BACK 수락: BVALID=%b -> AWREADY=%b WREADY=%b",
                 $time, s_axi_bvalid, s_axi_awready, s_axi_wready);
        @(posedge s_axi_aclk);                 // 2차 쓰기 수락
        @(posedge s_axi_aclk);                 // BRESP 수락
        @(negedge s_axi_aclk);
        s_axi_awvalid = 1'b0; s_axi_wvalid = 1'b0; s_axi_bready = 1'b0;
        check_read(16'h0, 32'h0000_1234);
        check_read(16'h4, 32'h0000_00FF);

        // [8] 쓰기(AW/W)와 읽기(AR) 동시 요청 : 5개 채널 동시 활성
        $display("\n-- [8] AW/W 와 AR 동시 발생 (Full-duplex) --");
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h0; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_ABCD; s_axi_wstrb = 4'b0011; s_axi_wvalid = 1'b1;
        s_axi_araddr = 16'h4; s_axi_arvalid = 1'b1;
        s_axi_bready = 1'b1;  s_axi_rready  = 1'b1;
        #1;   // 조합 논리(awready/wready/arready)가 정착할 때까지 대기
        $display("[%0t] FULLDUPLEX 요청: AWREADY=%b WREADY=%b ARREADY=%b",
                 $time, s_axi_awready, s_axi_wready, s_axi_arready);
        @(posedge s_axi_aclk); #1;
        $display("[%0t] FULLDUPLEX 응답: BVALID=%b RVALID=%b RDATA=0x%08h (이전 CTRL 값)",
                 $time, s_axi_bvalid, s_axi_rvalid, s_axi_rdata);
        @(negedge s_axi_aclk);
        s_axi_awvalid = 1'b0; s_axi_wvalid = 1'b0; s_axi_arvalid = 1'b0;
        @(posedge s_axi_aclk);
        @(negedge s_axi_aclk);
        s_axi_bready = 1'b0; s_axi_rready = 1'b0;
        check_read(16'h0, 32'h0000_ABCD);

        // [9] 최종 표시 값 설정 후 4자리 스캔 관찰
        $display("\n-- [9] DATA=0x89CD, CTRL=0x1F 설정 후 스캔 파형 관찰 --");
        axi_write(16'h0, 32'h0000_89CD, 4'b0011);
        axi_write(16'h4, 32'h0000_001F, 4'b0001);
        repeat (5) @(dut.an);
        #100;

        $display("\n===== 시뮬레이션 종료 : 에러 %0d건 =====", err_cnt);
        $finish;
    end

endmodule
```

## 상황을 확인하는 방법

| 단계 | 확인하는 것 | 방법 | 통과 기준 |
|---|---|---|---|
| 1단계 | AXI 쓰기가 레지스터에 반영됐는가 | `axi_write()` 후 `check_read(0x0/0x4, 기대값)`으로 되읽기 | 읽은 값 == 쓴 값, `BRESP=RRESP=0`, `wstrb` 보존 |
| 2단계 | 그 값이 실제 7-seg 핀(`an/dp/seg`)으로 나왔는가 | AXI 버스를 감시한 참조 모델(`shadow_data`/`shadow_ctrl`)으로 기대 `an/dp/seg`를 계산해 DUT 출력과 자동 비교 | `an`, `dp`, `seg` 전부 일치 (시뮬레이션 결과 4건 PASS, 에러 0건) |
| 파형 | 쓰기 → 표시 반영 타이밍 | Vivado XSim 파형에 `s_axi_*`와 `an/seg/dp`를 같은 타임라인에 표시 | 쓰기 핸드셰이크 후 최대 1 스캔 주기(≈0.66 ms) 내 반영 |
| 실기 | Basys3 보드 동작 | MicroBlaze에서 `(volatile uint32_t *)(0x40000000 + 0x0/0x4)`로 쓰기 / ILA 캡처 / 육안 확인 | `DATA=0x89CD, CTRL=0x1F` → digit0에 `D.` 표시, `CTRL=0x0F` → `89CD` 4자리 전부 표시 |

## 시나리오별 진짜 역할

| 시나리오 | 역할 | 확인 포인트 |
|---|---|---|
| [2][3][5][9] | 실제로 7-seg에 표시할 값(`DATA`, `CTRL`)을 쓰는 경우 | 쓴 값이 `an/dp/seg`로 그대로 재현되는지 |
| [4] | `wstrb`로 레지스터 일부만 바꾸는 경우 | 상위 바이트 `0x89` 보존 |
| [6] | 매핑되지 않은 주소 응답 확인 | `s_axi_rdata = 0` 반환 |
| [7] | 쓰기가 연속될 때 B응답 대기로 인한 Ready 비활성 관찰 | `bvalid=1`인 동안 `awready=wready=0` → 1사이클 공백 |
| [8] | 쓰기와 읽기 동시 요청 시 5채널 동작 관찰 | `BVALID`와 `RVALID` 동시 상승 (full-duplex) |


```verilog
`timescale 1ns / 1ps
// ============================================================================
// AXI4-Lite 동작 이해를 위한 테스트벤치 (axi_sevenseg / Basys3)
//
// AXI4-Lite는 5개의 채널로 구성됩니다.
//   AW (Write Address)  : s_axi_awaddr, s_axi_awvalid, s_axi_awready
//   W  (Write Data)     : s_axi_wdata, s_axi_wstrb, s_axi_wvalid, s_axi_wready
//   B  (Write Response) : s_axi_bresp, s_axi_bvalid, s_axi_bready
//   AR (Read Address)   : s_axi_araddr, s_axi_arvalid, s_axi_arready
//   R  (Read Data)      : s_axi_rdata, s_axi_rresp, s_axi_rvalid, s_axi_rready
//
// 핵심 규칙:
//   VALID와 READY가 같은 클록 포지티브 엣지에서 모두 1일 때 1회 전송이 성공합니다.
//   AXI4-Lite에는 버스트가 없으므로 전송 1회 = 1워드(단일 beat)입니다.
//   wstrb[k] = 1인 바이트만 실제로 기록됩니다 (k=0 → wdata[7:0]).
//   bresp / rresp = 2'b00 → OKAY
// ============================================================================
module tb_axi_sevenseg;

    parameter integer CLK_PERIOD = 10;   // Basys3 = 100 MHz

    reg                 s_axi_aclk;
    reg                 s_axi_aresetn;

    reg  [15:0]         s_axi_awaddr;
    reg                 s_axi_awvalid;
    wire                s_axi_awready;
    reg  [31:0]         s_axi_wdata;
    reg  [3:0]          s_axi_wstrb;
    reg                 s_axi_wvalid;
    wire                s_axi_wready;
    wire [1:0]          s_axi_bresp;
    wire                s_axi_bvalid;
    reg                 s_axi_bready;

    reg  [15:0]         s_axi_araddr;
    reg                 s_axi_arvalid;
    wire                s_axi_arready;
    wire [31:0]         s_axi_rdata;
    wire [1:0]          s_axi_rresp;
    wire                s_axi_rvalid;
    reg                 s_axi_rready;

    wire [6:0]          seg;
    wire [3:0]          an;
    wire                dp;

    integer err_cnt = 0;

    // 표시 자동 검증용 : AXI 버스에서 관찰한 값으로 기대 출력 모델을 만듦
    reg         check_display_en = 1'b0;
    reg [15:0]  shadow_data;
    reg [7:0]   shadow_ctrl;
    integer     dig;
    reg [6:0]   exp_seg;
    reg [3:0]   exp_an;
    reg         exp_dp;

    function [6:0] seg_of;      // gfedcba, 0 = ON (DUT와 독립적인 참조 모델)
        input [3:0] n;
        case (n)
            4'h0: seg_of = 7'b1000000;
            4'h1: seg_of = 7'b1111001;
            4'h2: seg_of = 7'b0100100;
            4'h3: seg_of = 7'b0110000;
            4'h4: seg_of = 7'b0011001;
            4'h5: seg_of = 7'b0010010;
            4'h6: seg_of = 7'b0000010;
            4'h7: seg_of = 7'b1111000;
            4'h8: seg_of = 7'b0000000;
            4'h9: seg_of = 7'b0010000;
            4'hA: seg_of = 7'b0001000;
            4'hB: seg_of = 7'b0000011;
            4'hC: seg_of = 7'b1000110;
            4'hD: seg_of = 7'b0100001;
            4'hE: seg_of = 7'b0000110;
            default: seg_of = 7'b0001110;
        endcase
    endfunction

    // AXI 쓰기 핸드셰이크를 감시해 기대 레지스터 값 갱신
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            shadow_data <= 16'h0000;
            shadow_ctrl <= 8'h0F;
        end else if (s_axi_awvalid && s_axi_wvalid && s_axi_awready && s_axi_wready) begin
            case (s_axi_awaddr[3:2])
                2'd0: begin
                    if (s_axi_wstrb[0]) shadow_data[7:0]  <= s_axi_wdata[7:0];
                    if (s_axi_wstrb[1]) shadow_data[15:8] <= s_axi_wdata[15:8];
                end
                2'd1: if (s_axi_wstrb[0]) shadow_ctrl <= s_axi_wdata[7:0];
                default: ;
            endcase
        end
    end

    // 100 MHz 클록
    initial s_axi_aclk = 1'b0;
    always #(CLK_PERIOD/2) s_axi_aclk = ~s_axi_aclk;

    // ---------------- DUT ----------------
    axi_sevenseg dut (
        .s_axi_aclk    (s_axi_aclk),
        .s_axi_aresetn (s_axi_aresetn),

        .s_axi_awaddr  (s_axi_awaddr),
        .s_axi_awvalid (s_axi_awvalid),
        .s_axi_awready (s_axi_awready),
        .s_axi_wdata   (s_axi_wdata),
        .s_axi_wstrb   (s_axi_wstrb),
        .s_axi_wvalid  (s_axi_wvalid),
        .s_axi_wready  (s_axi_wready),
        .s_axi_bresp   (s_axi_bresp),
        .s_axi_bvalid  (s_axi_bvalid),
        .s_axi_bready  (s_axi_bready),

        .s_axi_araddr  (s_axi_araddr),
        .s_axi_arvalid (s_axi_arvalid),
        .s_axi_arready (s_axi_arready),
        .s_axi_rdata   (s_axi_rdata),
        .s_axi_rresp   (s_axi_rresp),
        .s_axi_rvalid  (s_axi_rvalid),
        .s_axi_rready  (s_axi_rready),

        .seg           (seg),
        .an            (an),
        .dp            (dp)
    );

    // ------------------------------------------------------------------------
    // 프로토콜 모니터 : 핸드셰이크 성공 순간을 콘솔에 출력
    // (포지티브 엣지에서 NBA 반영 전 값을 읽으므로 ready/valid 관계가 정확히 보임)
    // ------------------------------------------------------------------------
    always @(posedge s_axi_aclk) begin
        if (s_axi_aresetn) begin
            if (s_axi_awvalid && s_axi_wvalid && s_axi_awready && s_axi_wready)
                $display("[%0t] AW/W HANDSHAKE  addr=0x%04h  wdata=0x%08h  strb=%b",
                         $time, s_axi_awaddr, s_axi_wdata, s_axi_wstrb);
            if (s_axi_bvalid && s_axi_bready)
                $display("[%0t] B  HANDSHAKE  BRESP=%b (OKAY)", $time, s_axi_bresp);
            if (s_axi_arvalid && s_axi_arready)
                $display("[%0t] AR HANDSHAKE  addr=0x%04h", $time, s_axi_araddr);
            if (s_axi_rvalid && s_axi_rready)
                $display("[%0t] R  HANDSHAKE  rdata=0x%08h  RRESP=%b (OKAY)",
                         $time, s_axi_rdata, s_axi_rresp);
        end
    end

    // 7세그먼트 스캔 전환 관찰 + 자동 비교
    // an/dp/seg는 sel보다 1 자리 주기 늦게 레지스터링되므로,
    // 실제로 켜진 자리를 an(active-low one-hot)에서 디코드해 기대값과 비교합니다.
    always @(dut.an) begin
        #1;
        if (s_axi_aresetn) begin
            casez (dut.an)
                4'b1110: dig = 0;
                4'b1101: dig = 1;
                4'b1011: dig = 2;
                4'b0111: dig = 3;
                default: dig = -1;
            endcase
            $display("[%0t] SCAN  digit=%0d  an=%b (active-low)  dp=%b  seg=%b (gfedcba, 0=ON)",
                     $time, dig, dut.an, dut.dp, dut.seg);

            if (check_display_en) begin
                if (dig < 0) begin          // digit enable 전부 OFF
                    exp_an  = 4'b1111;
                    exp_dp  = 1'b1;
                    exp_seg = seg_of(4'h0);
                end else begin
                    exp_an  = ~((4'b0001 << dig) & shadow_ctrl[3:0]);
                    exp_dp  = ~shadow_ctrl[4 + dig];
                    exp_seg = seg_of(shadow_data[dig*4 +: 4]);
                end
                if (dut.an === exp_an && dut.dp === exp_dp && dut.seg === exp_seg)
                    $display("PASS : display digit=%0d  an=%b dp=%b seg=%b", dig, dut.an, dut.dp, dut.seg);
                else begin
                    $display("ERROR: display digit=%0d  got an=%b dp=%b seg=%b | exp an=%b dp=%b seg=%b",
                             dig, dut.an, dut.dp, dut.seg, exp_an, exp_dp, exp_seg);
                    err_cnt = err_cnt + 1;
                end
            end
        end
    end

    // ------------------------------------------------------------------------
    // AXI4-Lite 마스터 태스크 : 신호를 네거티브 엣지에서 바꾸고 엣지에서 대기
    // ------------------------------------------------------------------------
    task axi_write;
        input  [15:0] addr;
        input  [31:0] wdata;
        input  [3:0]  strb;
        begin
            @(negedge s_axi_aclk);
            s_axi_awaddr  = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata   = wdata;
            s_axi_wstrb   = strb;
            s_axi_wvalid  = 1'b1;
            s_axi_bready  = 1'b1;          // 응답을 받을 준비

            // AWVALID & WVALID & AWREADY & WREADY
            @(posedge s_axi_aclk);
            while (!(s_axi_awready && s_axi_wready)) @(posedge s_axi_aclk);

            @(negedge s_axi_aclk);
            s_axi_awvalid = 1'b0;
            s_axi_wvalid  = 1'b0;

            // BVALID & BREADY
            @(posedge s_axi_aclk);
            while (!s_axi_bvalid) @(posedge s_axi_aclk);
            if (s_axi_bresp !== 2'b00) begin
                $display("ERROR: BRESP = %b", s_axi_bresp);
                err_cnt = err_cnt + 1;
            end
            @(negedge s_axi_aclk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_read;
        input  [15:0] addr;
        output [31:0] rdata;
        begin
            @(negedge s_axi_aclk);
            s_axi_araddr  = addr;
            s_axi_arvalid = 1'b1;
            s_axi_rready  = 1'b0;

            // ARVALID & ARREADY
            @(posedge s_axi_aclk);
            while (!s_axi_arready) @(posedge s_axi_aclk);

            @(negedge s_axi_aclk);
            s_axi_arvalid = 1'b0;
            s_axi_rready  = 1'b1;          // 응답을 받을 준비

            // RVALID & RREADY
            @(posedge s_axi_aclk);
            while (!s_axi_rvalid) @(posedge s_axi_aclk);
            rdata = s_axi_rdata;
            if (s_axi_rresp !== 2'b00) begin
                $display("ERROR: RRESP = %b", s_axi_rresp);
                err_cnt = err_cnt + 1;
            end
            @(negedge s_axi_aclk);
            s_axi_rready = 1'b0;
        end
    endtask

    task check_read;
        input  [15:0] addr;
        input  [31:0] exp;
        reg    [31:0] got;
        begin
            axi_read(addr, got);
            if (got !== exp) begin
                $display("ERROR: read(0x%04h) expected 0x%08h, got 0x%08h", addr, exp, got);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS : read(0x%04h) = 0x%08h", addr, got);
            end
        end
    endtask

    // ------------------------------------------------------------------------
    // 시나리오
    // ------------------------------------------------------------------------
    initial begin
        s_axi_aresetn = 1'b0;
        s_axi_awaddr  = 0; s_axi_awvalid = 0;
        s_axi_wdata   = 0; s_axi_wstrb   = 0; s_axi_wvalid = 0;
        s_axi_bready  = 0;
        s_axi_araddr  = 0; s_axi_arvalid = 0;
        s_axi_rready  = 0;

        repeat (3) @(posedge s_axi_aclk);
        s_axi_aresetn = 1'b1;
        $display("\n===== AXI4-Lite 시뮬레이션 시작 (리셋 해제) =====\n");

        // [1] 리셋 후 초기값 : DATA = 0x0000, CTRL = 0x0F
        $display("-- [1] 리셋 직후 레지스터 읽기 --");
        check_read(16'h0, 32'h0000_0000);
        check_read(16'h4, 32'h0000_000F);

        // [2] 0x0 DATA 쓰기 (전체 2바이트)
        $display("\n-- [2] 0x0 DATA = 0x89AB 쓰기 (wstrb = 4'b0011) --");
        axi_write(16'h0, 32'h0000_89AB, 4'b0011);
        check_read(16'h0, 32'h0000_89AB);

        // [3] 0x4 CTRL 쓰기 : digit 전부 OFF, DP 전부 ON
        $display("\n-- [3] 0x4 CTRL = 0xF0 쓰기 (digit OFF, DP 전부 ON) --");
        axi_write(16'h4, 32'h0000_00F0, 4'b0001);
        check_read(16'h4, 32'h0000_00F0);

        // [4] wstrb 부분 쓰기 : 하위 바이트만 변경, 상위 바이트 보존
        $display("\n-- [4] 0x0 하위 바이트만 0xCD로 부분 쓰기 (wstrb = 4'b0001) --");
        axi_write(16'h0, 32'h0000_00CD, 4'b0001);
        check_read(16'h0, 32'h0000_89CD);   // 0x89 유지 확인

        // [5] 실제 표시 설정 : digit0 ON + digit0 DP ON
        $display("\n-- [5] 0x4 CTRL = 0x1F 쓰기 (digit0 ON, DP0 ON) --");
        axi_write(16'h4, 32'h0000_001F, 4'b0001);
        check_read(16'h4, 32'h0000_001F);

        // [6] 매핑되지 않은 주소 읽기 → 0
        $display("\n-- [6] 미매핑 주소 0x8 읽기 --");
        check_read(16'h8, 32'h0000_0000);

        // [7] 백투백 쓰기 : BVALID=1 동안 AWREADY/WREADY=0 이 되어 대기하는 모습
        $display("\n-- [7] 백투백 쓰기 (BRESP 대기로 인한 1사이클 공백 관찰) --");
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h0; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_1234; s_axi_wstrb = 4'b0011; s_axi_wvalid = 1'b1;
        s_axi_bready = 1'b1;
        @(posedge s_axi_aclk);                 // 1차 쓰기 수락
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h4; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_00FF; s_axi_wstrb = 4'b0001; s_axi_wvalid = 1'b1;
        #1;
        $display("[%0t] BACK2BACK 대기: BVALID=%b -> AWREADY=%b WREADY=%b",
                 $time, s_axi_bvalid, s_axi_awready, s_axi_wready);
        @(posedge s_axi_aclk);                 // BRESP 수락 → BVALID 클리어
        @(negedge s_axi_aclk); #1;
        $display("[%0t] BACK2BACK 수락: BVALID=%b -> AWREADY=%b WREADY=%b",
                 $time, s_axi_bvalid, s_axi_awready, s_axi_wready);
        @(posedge s_axi_aclk);                 // 2차 쓰기 수락
        @(posedge s_axi_aclk);                 // BRESP 수락
        @(negedge s_axi_aclk);
        s_axi_awvalid = 1'b0; s_axi_wvalid = 1'b0; s_axi_bready = 1'b0;
        check_read(16'h0, 32'h0000_1234);
        check_read(16'h4, 32'h0000_00FF);

        // [8] 쓰기(AW/W)와 읽기(AR) 동시 요청 : 5개 채널 동시 활성
        $display("\n-- [8] AW/W 와 AR 동시 발생 (Full-duplex) --");
        @(negedge s_axi_aclk);
        s_axi_awaddr = 16'h0; s_axi_awvalid = 1'b1;
        s_axi_wdata  = 32'h0000_ABCD; s_axi_wstrb = 4'b0011; s_axi_wvalid = 1'b1;
        s_axi_araddr = 16'h4; s_axi_arvalid = 1'b1;
        s_axi_bready = 1'b1;  s_axi_rready  = 1'b1;
        #1;   // 조합 논리(awready/wready/arready)가 정착할 때까지 대기
        $display("[%0t] FULLDUPLEX 요청: AWREADY=%b WREADY=%b ARREADY=%b",
                 $time, s_axi_awready, s_axi_wready, s_axi_arready);
        @(posedge s_axi_aclk); #1;
        $display("[%0t] FULLDUPLEX 응답: BVALID=%b RVALID=%b RDATA=0x%08h (이전 CTRL 값)",
                 $time, s_axi_bvalid, s_axi_rvalid, s_axi_rdata);
        @(negedge s_axi_aclk);
        s_axi_awvalid = 1'b0; s_axi_wvalid = 1'b0; s_axi_arvalid = 1'b0;
        @(posedge s_axi_aclk);
        @(negedge s_axi_aclk);
        s_axi_bready = 1'b0; s_axi_rready = 1'b0;
        check_read(16'h0, 32'h0000_ABCD);

        // [9] 최종 표시 값 설정 후 4자리 스캔 관찰
        $display("\n-- [9] DATA=0x89CD, CTRL=0x1F 설정 후 스캔 파형 관찰 --");
        axi_write(16'h0, 32'h0000_89CD, 4'b0011);
        axi_write(16'h4, 32'h0000_001F, 4'b0001);
        @(dut.an);                 // 쓰기 반영 경계 1회 건너뜀
        check_display_en = 1'b1;   // 이후 4자리 표시를 자동으로 기대값과 비교
        repeat (4) @(dut.an);
        check_display_en = 1'b0;
        #100;

        $display("\n===== 시뮬레이션 종료 : 에러 %0d건 =====", err_cnt);
        $finish;
    end

endmodule
```
