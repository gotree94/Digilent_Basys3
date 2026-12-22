# 04. Vivado 2022.2 — MicroBlaze Block Design

## 1. 새 프로젝트

1. Vivado 2022.2 → Create Project
2. RTL Project 선택, Do not specify sources (처음에는)
3. Boards에서 Digilent Basys3가 설치되어 있으면 선택. 없으면 Parts에서 `xc7a35tcpg236-1`.
4. Create Block Design: `design_1`

## 2. IP Repository 등록

1. HLS export 결과를 압축 해제합니다.
2. Settings → IP → Repository → Add Repository
3. 압축 해제한 IP 폴더를 선택합니다.
4. IP Catalog에서 `mnist_mlp` 검색
5. IP가 보이지 않으면 repository path, component.xml, IP catalog refresh를 확인합니다.

## 3. MicroBlaze 구성

1. Add IP → MicroBlaze
2. Run Block Automation
3. Local Memory를 포함하도록 설정합니다.
4. Debug Module은 학습/디버깅 단계에서는 활성화 권장
5. AXI peripheral 연결용 AXI 인터커넥트가 생성되었는지 확인
6. Clock과 reset이 모두 연결되어야 합니다.

MicroBlaze local memory는 프로그램 실행용입니다. MNIST image buffer BRAM과 별도로 두는 것을 권장합니다.

## 4. 주변 IP 추가

- AXI Uartlite: PC와 UART 통신
- AXI BRAM Controller: MicroBlaze가 이미지 BRAM에 접근
- Block Memory Generator: True Dual Port RAM
- `mnist_mlp`: HLS inference IP
- Processor System Reset
- Clock Wizard는 보드 100 MHz 입력을 사용하도록 구성

## 5. Clock / Reset

모든 AXI IP와 HLS IP를 같은 100 MHz clock domain으로 시작하면 초기 디버깅이 단순합니다. MicroBlaze, AXI interconnect, BRAM controller, HLS `ap_clk`에 동일 clock을 연결하고 reset polarity를 확인하세요. 서로 다른 clock을 쓰면 CDC 처리가 필요합니다.

## 6. Dual-port BRAM 연결 — 핵심

AXI BRAM Controller는 AXI transaction을 BRAM native interface로 바꿉니다. HLS `ap_memory`는 native memory protocol이므로 두 IP를 직접 AXI로 연결하는 것이 아니라 같은 dual-port memory의 서로 다른 포트를 사용합니다.

```text
MicroBlaze
   │ AXI
AXI Interconnect
   │
AXI BRAM Controller
   │ BRAM_PORTA
   ▼
┌───────────────────────────┐
│ Block Memory Generator    │
│ True Dual Port RAM        │
│ Port A: CPU read/write    │
│ Port B: HLS read          │
└───────────────────────────┘
   ▲
   │ Port B native signals
HLS mnist_mlp image ap_memory
```

연결할 신호는 **HLS export RTL과 Block Memory Generator 설정을 기준으로** 맞춥니다. 대표적인 HLS 포트는 `image_address0`, `image_ce0`, `image_q0`, `image_we0`, `image_d0`입니다. BRAM Port B의 `addr`, `en`, `dout`, `we`, `din`에 대응시킵니다. 실제 신호 폭과 read latency를 반드시 확인하세요.

HLS가 read-only로 생성되면 write enable/data는 사용하지 않습니다. BRAM Port B가 write-enable을 요구하는 구성이라면 0으로 고정합니다. HLS memory read protocol과 BRAM output register 설정이 일치하지 않으면 읽기 데이터가 한 사이클 어긋날 수 있습니다. C/RTL Co-simulation 및 보드 디버그에서 이 부분을 확인하세요.

## 7. Address Editor

1. Validate Design
2. Address Editor → Assign All
3. `mnist_mlp/s_axi_CTRL` 주소 범위 확인
4. `axi_bram_ctrl` 주소 범위 확인
5. UARTLite 주소 확인
6. Address map을 캡처/기록

주소는 예시값을 복사하지 말고 생성된 Address Editor 결과를 사용합니다.

## 8. UART 외부 포트

AXI Uartlite의 `rx`와 `tx`를 Make External로 top-level에 노출합니다. Basys3의 Digilent master XDC에서 USB-UART RX/TX에 연결되는 FPGA 핀을 찾아 정확히 제약합니다. `vivado/basys3_master.xdc`의 주석 처리된 예시 핀을 검증 없이 사용하지 마세요.

## 9. Bitstream과 XSA

1. Validate Design 성공
2. Generate Output Products
3. Create HDL Wrapper
4. Run Synthesis
5. Run Implementation
6. DRC 확인
7. Generate Bitstream
8. File → Export → Export Hardware (Include bitstream)
9. XSA 저장

## 10. 체크리스트

- [ ] MicroBlaze local memory 연결
- [ ] UARTLite AXI 연결
- [ ] AXI BRAM Controller와 TDP BRAM Port A 연결
- [ ] HLS image 포트와 BRAM Port B 연결
- [ ] HLS CTRL AXI 연결
- [ ] 모든 clock/reset 연결
- [ ] 주소 자동 할당
- [ ] UART RX/TX XDC 적용
- [ ] Validate Design 통과
- [ ] Bitstream 생성 및 XSA export
