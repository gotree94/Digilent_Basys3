# 04. Vivado 2022.2 통합 가이드

이 문서는 Vitis HLS에서 export한 `mnist_mlp` IP를 Basys3 MicroBlaze 시스템에 연결하는 절차를 설명합니다.

## 1. 사전 준비물

- Vivado 2022.2
- Basys3 보드 파일 설치
- HLS export 결과: **현재 패키지에는 `vivado/export.zip`이 들어 있습니다** (`hls/ip_export/`는 `run_hls.tcl` 실행 시 생기는 폴더)
- 이 프로젝트의 `hls/src/weights_int8.h`, `weights_scale.h`가 반영된 상태로 합성된 IP

> `vivado/export.zip`은 `component.xml`(`xilinx.com:hls:mnist_mlp:1.0`)을 포함한 **완전한 IP Catalog 패키지**입니다. 아래 6장 순서대로 압축 해제 → Repository 등록 → IP Catalog 갱신을 거치면 Vivado가 `mnist_mlp`를 인식합니다.

## 2. Vivado 프로젝트 생성

1. Vivado 실행 → `Create Project`
2. 이름 예: `basys3_mnist_hls`
3. Project Type: `RTL Project`
4. Board: **Basys3** 선택
5. Finish

## 3. Block Design 생성

1. `Create Block Design`, 이름 `system`
2. `MicroBlaze` IP 추가
3. `Run Block Automation`
   - Preset: Microcontroller 권장
   - Local Memory: 64KB 이상 권장
   - Debug: MDM 활성화

## 4. 클럭/리셋

1. `Clocking Wizard` 추가
   - 입력: Basys3 100MHz sys_clock
   - 출력: `clk_out1 = 100MHz`
2. `Processor System Reset` 추가
   - `slowest_sync_clk` = 100MHz
   - `ext_reset_in` = 보드 리셋(BTNC 등)
   - `locked` = Clocking Wizard locked

## 5. AXI 주변장치 추가

다음 IP를 추가하고 `Run Connection Automation`을 수행합니다.

| IP | 용도 |
|---|---|
| AXI Uartlite | PC 터미널 로그 |
| AXI GPIO | LED/7세그/버튼 |
| AXI BRAM Controller | HLS IP의 image 버퍼 접근 |
| AXI Timer | 추론 사이클 측정(선택) |

### 5-1. BRAM 구성 예시
- AXI BRAM Controller를 1개 추가
- BRAM(Block RAM Generator)을 1개 추가
- BRAM 포트를 AXI BRAM Controller와 HLS IP `image` 포트에 연결

주의: HLS IP의 `image`가 BRAM 인터페이스로 합성되어야 이 연결이 가능합니다.

### 5-2. GPIO 구성 예시
- LED용: 16-bit output
- 버튼용: 5-bit input
- (선택) 스위치용: 16-bit input

## 6. HLS IP 추가 (IP Repository 등록 상세)

Vitis HLS의 `Export RTL`은 Vivado가 읽을 수 있는 **IP Catalog 패키지**를 만듭니다. 이 패키지를 Vivado의 **IP Repository(사용자 IP 저장소)** 에 등록하면 Block Design의 IP Catalog에서 `mnist_mlp`를 검색해 꺼내 쓸 수 있습니다.

### 6-0. 먼저 export 산출물 확인 / 압축 해제

현재 프로젝트의 export 결과는 `C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\export.zip` 입니다. (`run_hls.tcl`을 그대로 실행했다면 `hls\ip_export\` 폴더가 생깁니다.)

**Vivado의 `IP → Repository`는 폴더만 등록받습니다. `.zip` 파일을 직접 선택하면 인식되지 않습니다.** 따라서 zip을 먼저 풀어야 합니다.

```text
vivado\export.zip  ──[압축 해제]──▶  vivado\mnist_mlp_ip\
                                      ├── component.xml            ← IP 정의, 이 파일이 반드시 필요
                                      ├── hdl\verilog\mnist_mlp.v  ← 합성된 Top RTL
                                      ├── hdl\verilog\*.dat        ← 가중치 ROM 초기값
                                      ├── drivers\mnist_mlp_v1_0\src\xmnist_mlp_hw.h
                                      └── xgui\mnist_mlp_v1_0.tcl
```

- Windows 탐색기: `export.zip` 우클릭 → **모두 추출** → 대상을 `C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\mnist_mlp_ip` 로 지정
- PowerShell:
  ```powershell
  Expand-Archive -LiteralPath 'C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\export.zip' `
                 -DestinationPath 'C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\mnist_mlp_ip' -Force
  Get-ChildItem 'C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\mnist_mlp_ip\component.xml'
  ```
- **확인:** `component.xml`이 바로 그 폴더 안에 있어야 합니다. 한 단계 더 깊은 `...\mnist_mlp_ip\export\component.xml`로 풀렸다면 그 `component.xml`이 있는 폴더를 repo로 지정하거나, 압축을 다시 풀어 최상위로 맞춥니다.

### 6-1. GUI로 IP Repository 등록

1. Vivado에서 프로젝트를 열고 **`Tools → Settings → IP → Repository`** (또는 Flow Navigator의 `PROJECT MANAGER → Settings → IP → Repository`)
2. **`+` (Add Repository)** 버튼 클릭
3. 6-0에서 압축 해제한 폴더 **`C:\Users\Administrator\Desktop\Basys3_MNIST_HLS\vivado\mnist_mlp_ip`** 를 선택 → **OK**
4. 목록에 해당 경로가 추가된 것을 확인하고 **Apply → OK**
5. 좌측 **IP Catalog** 창을 열고(안 보이면 `Window → IP Catalog`) 검색창에 `mnist_mlp` 입력
6. **`xilinx.com:hls:mnist_mlp:1.0`** 이 표시되면 등록 성공. 안 보이면 IP Catalog 빈 곳 우클릭 → **Refresh IP Catalog**

> `Tools → Settings → IP → Repository`는 **프로젝트별 설정**입니다. Vivado를 새로 열거나 다른 프로젝트에서 쓸 때도 다시 등록해야 합니다. 경로에 한글/공백이 없으므로 위 경로 그대로 쓰면 안전합니다.

### 6-2. Tcl로 등록 (GUI 대신 한 줄로)

Vivado Tcl Console에서 아래를 실행해도 동일합니다.

```tcl
set_property ip_repo_paths {C:/Users/Administrator/Desktop/Basys3_MNIST_HLS/vivado/mnist_mlp_ip} [current_project]
update_ip_catalog
```

경로는 **슬래시(`/`)** 사용을 권장합니다. 등록 후 `get_ipdefs *mnist_mlp*` 로 `xilinx.com:hls:mnist_mlp:1.0`이 나오는지 확인하세요.

### 6-3. Block Design에 배치하고 연결

1. IP Catalog에서 **`mnist_mlp`** 를 더블클릭하거나 Block Design으로 드래그
2. **`Run Connection Automation`** 실행
   - `s_axi_CTRL` → MicroBlaze의 AXI Interconnect/SmartConnect에 연결 (자동)
   - `aclk` → 100 MHz 클럭, `aresetn` → `proc_sys_reset`의 `peripheral_aresetn` (자동)
3. **자동 연결되지 않는 포트를 수동으로 연결:**
   - `image` (BRAM 인터페이스, 784B) ↔ **AXI BRAM Controller가 연결된 BRAM**의 미사용 포트 (`BRAM_PORTA` 등). 5-1절에서 BRAM을 1개만 만들고 AXI BRAM Controller가 이미 포트를 쓰고 있다면, **BRAM Generator를 Dual Port 또는 2개 인스턴스**로 구성해 한쪽은 AXI BRAM Controller, 다른 한쪽은 `mnist_mlp/image`에 붙입니다.
   - HLS IP의 `image` 포트가 안 보이면 `docs/03_Vitis_HLS_Implementation.md`의 `INTERFACE bram`, `BIND_STORAGE` 프라그마와 Synthesis 리포트를 확인하세요.
4. **Validate Design (F6)** → 저장 → `Generate Bitstream` → `Export Hardware (Include bitstream)`

### 6-4. HLS를 다시 export했을 때 IP 갱신

가중치(`weights_int8.h`)나 스케일을 바꿔 HLS를 재합성·재export했다면, **Vivado는 예전 IP 캐시를 계속 쓸 수 있습니다.** 아래 순서로 갱신하세요.

1. 새 `export.zip`을 같은 폴더(`vivado\mnist_mlp_ip`)에 **덮어쓰기로 압축 해제**
2. Vivado Tcl Console:
   ```tcl
   update_ip_catalog -rebuild
   report_ip_status
   ```
3. `report_ip_status`에서 `mnist_mlp`가 **Upgrade / Out of date** 로 나오면 BD의 `mnist_mlp` 우클릭 → **Upgrade Selected** (또는 삭제 후 IP Catalog에서 다시 배치)
4. **타임스탬프 확인:** 생성된 `mnist_mlp.v` / `*.dat`가 새 export 시각인지, `Generate Block Design` → `Generate Bitstream`까지 다시 돌렸는지 확인

> Vivado가 IP를 사용하면서 `vivado/ip_user_files/` 와 `vivado/managed_ip_project/` 를 **자동 생성**합니다. 이 폴더들은 정상적인 관리용 산출물입니다. IP 인식이 꼬였다고 판단될 때만 Vivado를 끈 뒤 이 두 폴더를 지우고 프로젝트를 다시 열면 캐시가 재구성됩니다.

### 6-5. 등록/인식 트러블슈팅

| 증상 | 원인 / 해결 |
|---|---|
| `IP → Repository`에 `export.zip`을 선택할 수 없음 | 정상. Vivado는 **폴더**만 받습니다. 6-0처럼 압축 해제한 폴더를 지정하세요. |
| 폴더를 추가했는데 IP Catalog에 `mnist_mlp`가 안 보임 | `component.xml`이 그 폴더(또는 하위 한 단계)에 있는지 확인 → IP Catalog **Refresh** → `get_ipdefs *mnist_mlp*` 로 확인 |
| IP는 보이는데 `s_axi_CTRL` / `image` 포트가 없음 | 이전 버전 IP 캐시. `update_ip_catalog -rebuild` 후 BD에서 IP Upgrade/재배치 |
| `image` 포트만 안 보임 | HLS 합성 시 `bram` 인터페이스가 적용되지 않음. `INTERFACE bram port=image` + `BIND_STORAGE ... impl=bram` 확인 후 HLS 재export |
| 새 가중치가 반영 안 됨 | `weights_int8.h` 수정 뒤 HLS `open_project -reset` 재합성 → 재export → 6-4 갱신까지 필요 |
| `ap_start`를 써도 `ap_done`이 안 올라옴 | `s_axi_CTRL`의 `aclk`/`aresetn` 연결, AXI 주소 디코드(`Address Editor`), BRAM 데이터 기록 순서(이미지 먼저 쓰고 `ap_start=1`) 확인 |

### 6-6. 외부 포트
`led`, `btn`, `sw`, `uart` 등은 보드 인터페이스 자동 연결을 사용하면 편합니다.

## 7. Address Editor 확인

Vitis에서 사용할 주소를 기록합니다.

예시:
| peripheral | base address |
|---|---|
| mnist_mlp s_axi_CTRL | 0x44A0_0000 |
| AXI BRAM Controller | 0xC000_0000 |
| AXI Timer | 0x41C0_0000 |

이 값은 `xparameters.h`에서 다시 확인합니다. `mnist_mlp` 내부 레지스터 오프셋은 export 패키지의 `drivers/mnist_mlp_v1_0/src/xmnist_mlp_hw.h`에 정의되어 있습니다(`0x00` CTRL, `0x10` pred, `0x14` pred_vld, `0x40~0x7F` scores).

## 8. 제약(XDC)

Basys3 보드 인터페이스를 사용하면 대부분 자동 할당됩니다. 수동으로 할당해야 한다면 Digilent Basys3 Master XDC를 참고합니다.

예시(LED/버튼/BTN reset):
```tcl
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
```

이 템플릿의 핵심은 HLS IP ↔ BRAM ↔ MicroBlaze 연결이므로, XDC는 프로젝트 스타일에 맞게 조정하면 됩니다.

## 9. 검증/빌드

1. `Validate Design`
2. HDL Wrapper 생성
3. `Generate Bitstream`
4. `Export Hardware` → **Include bitstream** 체크
5. `.xsa` 저장

## 10. 자주 발생하는 문제

### 10-1. `image` 포트가 안 보임
HLS 합성 시 `bram` 인터페이스가 적용되었는지 확인합니다. `BIND_STORAGE`와 `INTERFACE bram` 프라그마를 확인하세요.

### 10-2. BRAM 데이터가 안 읽힘
- AXI BRAM Controller 주소가 Vitis 코드의 `XPAR_AXI_BRAM_CTRL_IMG_BASEADDR`와 일치하는지 확인
- BRAM width/depth가 최소 784바이트(권장 1024 or 2048 bytes)인지 확인

### 10-3. HLS IP가 done을 안 올림
- `ap_start`가 실제로 기록되었는지 ILA 또는 레지스터 리드백으로 확인
- `s_axilite` 클럭/리셋이 올바르게 연결되었는지 확인

### 10-4. 타이밍 실패
Layer1 루프를 완전 언롤한 경우 자원/타이밍이 급증할 수 있습니다. 기본 템플릿은 시간 분할 구조이므로 가능한 한 기본 상태에서 먼저 성공시키세요.

## 11. 다음 단계

XSA가 준비되면 `docs/05_Vitis_Firmware_and_Demo.md`로 넘어가 펌웨어를 빌드합니다.
