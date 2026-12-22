# Basys3 LED 예제 — Vivado Tcl 스크립트 생성 및 실행 상세 가이드

대상 스크립트: `C:\Users\user\Desktop\build_basys3_led_basic.tcl`
대상 디자인: `led_basic.v` + `basys3_led_basic.xdc` → `led_basic.bit`
검증 환경: Vivado 2022.2 / Windows / `xc7a35tcpg236-1` (Basys3)

---

## 1. Tcl 스크립트가 하는 일 한눈에 보기

Vivado GUI에서 손으로 클릭하는 아래 작업을 한 파일로 자동화합니다.

| 단계 | GUI 동작 | Tcl 명령 |
| --- | --- | --- |
| 1 | 작업 폴더 준비 | `set`, `file mkdir` |
| 2 | `.v` 소스 파일 작성 | `open` / `puts` / `close` |
| 3 | `.xdc` 제약 파일 작성 | `open` / `puts` / `close` |
| 4 | New Project (Part/Board 지정) | `create_project`, `set_property board_part` |
| 5 | Add Sources / Add Constraints | `add_files -fileset` |
| 6 | Top Module 지정 | `set_property top`, `update_compile_order` |
| 7 | Run Synthesis | `launch_runs synth_1`, `wait_on_run` |
| 8 | Run Implementation + Generate Bitstream | `launch_runs impl_1 -to_step write_bitstream`, `wait_on_run` |
| 9 | `.bit` 경로 확인 | `glob`, `puts` |

---

## 2. Tcl 문법 기초 (이 스크립트에서 쓰는 것만)

```tcl
# 주석은 # 로 시작 (줄의 맨 앞 또는 명령 뒤 세미콜론 이후)
set name "value"          ;# 변수 대입, 사용할 때는 $name
set path [file join a b]  ;# [ ] 는 명령 실행 결과로 치환
set text { ... }          ;# { } 는 내부 치환을 막는 그대로의 문자열
puts "INFO: $name"        ;# 출력
```

핵심 포인트:

- **`{ ... }` 중괄호 블록**: Verilog의 `led[15:0]`, XDC의 `{led[0]}` 같은 대괄호/중괄호가 Tcl에서 명령으로 오해되지 않도록 **치환을 끄는** 역할을 합니다. 그래서 소스 본문을 통째로 변수에 넣을 때 반드시 사용합니다.
- **`[ ... ]` 대괄호**: 안의 Tcl 명령을 먼저 실행하고 그 결과값으로 바꿉니다. 예: `[file dirname [file normalize [info script]]]`.
- **`file` 명령**: OS 독립적인 경로 처리. `file join`, `file dirname`, `file normalize`, `file mkdir`, `file exists`.
- **`catch {명령} msg`**: 명령이 실패해도 스크립트가 즉시 멈추지 않고 오류 메시지를 `msg`에 받습니다. 보드 파일이 안 깔린 환경 대비용.
- **`glob -nocomplain 패턴`**: 와일드카드(`*.bit`)로 파일을 찾고, 없으면 에러 대신 빈 리스트를 반환.
- **리스트 조작**: `get_board_parts` 결과는 리스트 → `lsort`, `llength`, `lindex`로 원하는 항목 선택.

---

## 3. 스크립트 섹션별 상세 해설

### 3-1. 경로 설정 — 스크립트 위치 기준으로 동작하게 하기

```tcl
set script_dir [file dirname [file normalize [info script]]]
set project_name "basys3_led_basic"
set project_dir [file join $script_dir "${project_name}_prj"]
set src_dir [file join $script_dir "src"]

file mkdir $src_dir
```

- `[info script]` : 현재 실행 중인 `.tcl` 파일의 경로
- `file normalize` : 상대 경로(`.\foo.tcl`)를 절대 경로로 변환
- `file dirname` : 파일명을 떼고 폴더만 추출
- 이렇게 하면 **어느 디렉터리에서 실행해도** 결과물이 항상 Tcl 파일 옆에 생깁니다. (Vivado의 현재 작업 디렉터리에 의존하지 않음)
- `file mkdir` : 이미 있으면 아무 일도 하지 않음 (안전)

### 3-2. Verilog 소스 자동 생성

```tcl
set v_file [file join $src_dir "led_basic.v"]

set v_src {
`timescale 1ns / 1ps
// ============================================================
module led_basic (
    output wire [15:0] led
);
    assign led[7:0]   = 8'b0101_0101;
    assign led[15:8]  = 8'b1000_0001;
endmodule
}

set fp [open $v_file "w"]
puts -nonewline $fp $v_src
close $fp
```

- `open $v_file "w"` : 쓰기 모드로 열기 (없으면 생성, 있으면 덮어쓰기)
- `puts -nonewline` : 변수 문자열 끝에 자동 개행을 붙이지 않음. `{` 바로 다음 줄부터 시작하므로 첫 줄이 빈 줄이 되지 않게 하려면 의도적으로 조정합니다.
- **주의**: 원래 코드의 `` `timescale 1ns / 1ps// === `` 처럼 컴파일러 디렉티브와 `//` 주석이 한 줄에 붙으면 파서에 따라 문제될 수 있어, 스크립트에서는 `1ps` 뒤에 개행을 넣었습니다.
- 이 방식 대신 **이미 `.v` 파일이 따로 있다면** 이 블록을 지우고 `set v_file "C:/.../led_basic.v"`만 지정해도 됩니다.

### 3-3. XDC 제약 자동 생성

```tcl
set xdc_file [file join $src_dir "basys3_led_basic.xdc"]

set xdc_src {
## LEDs
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
...
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
}

set fp [open $xdc_file "w"]
puts -nonewline $fp $xdc_src
close $fp
```

- XDC 자체가 Tcl 문법이므로 `{ ... }` 블록에 그대로 담아 써도 내부의 `[get_ports ...]`가 실행되지 않습니다. (나중에 Vivado가 XDC 파일을 읽을 때 실행됨)
- `PACKAGE_PIN` : Basys3의 LD0~LD15 물리 핀 매핑
- `IOSTANDARD LVCMOS33` : Basys3 뱅크 전압 3.3V
- `CONFIG_VOLTAGE 3.3` / `CFGBVS VCCO` : 7 시리즈 설정 뱅크 전압 지정

### 3-4. 프로젝트 생성 + 보드 파트 자동 인식

```tcl
create_project $project_name $project_dir -part xc7a35tcpg236-1 -force

set basys3_parts [lsort [get_board_parts -quiet -filter {NAME =~ "*basys3*"}]]
if {[llength $basys3_parts] > 0} {
    set_property board_part [lindex $basys3_parts end] [current_project]
    puts "INFO:Board part: [lindex $basys3_parts end]"
} else {
    puts "INFO:No Basys3 board_part installed; using part xc7a35tcpg236-1 only."
}
```

- `create_project 이름 경로 -part 부품명 -force`
  - `-force` : 같은 이름 프로젝트가 이미 있으면 덮어씀 (반복 실행 편의)
  - `-part xc7a35tcpg236-1` : Basys3의 Artix-7 칩. **보드 파일이 안 설치돼도 이 값만으로 빌드 가능**
- `get_board_parts -filter {NAME =~ "*basys3*"}` : 앞서 수동 설치한 Digilent Basys3 보드 정의를 조회
  - `-quiet` : 보드가 하나도 없을 때 경고를 억제
  - `lsort` + `lindex ... end` : 설치된 버전 중 가장 최신(사전순 마지막, 예: `digilentinc.com:basys3:part0:1.2`)을 선택
- `board_part`가 설정되면 Vivado 프로젝트가 "Basys3 보드"로 인식되어 보드 인터페이스/기본 제약을 쓸 수 있습니다.
- **하드코딩하지 않는 이유**: PC마다 보드 파일 버전(`1.1`, `1.2` 등)이 달라 `1.1`을 고정하면 `ERROR: [Board 49-71]`이 날 수 있습니다.

### 3-5. 파일 추가 및 Top 설정

```tcl
add_files -fileset sources_1 $v_file
add_files -fileset constrs_1 $xdc_file

set_property top led_basic [current_fileset]
update_compile_order -fileset sources_1
```

- `sources_1` : Design Sources, `constrs_1` : Constraints 폴더에 해당하는 fileset
- `set_property top <모듈명>` : 최상위 모듈 지정 (지정하지 않으면 구현 단계에서 "top module not found" 오류)
- `update_compile_order` : 의존성 순서 재정렬 (여러 파일일 때 중요)

### 3-6. 합성 → 구현 → 비트스트림

```tcl
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    error "ERROR:Synthesis failed"
}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "ERROR:Implementation/bitstream failed"
}
```

- `launch_runs` : 백그라운드로 Vivado 실행을 시작. `-jobs 4`는 병렬 스레드 수
- `wait_on_run` : 해당 run이 끝날 때까지 대기 (필수! 없으면 다음 명령이 바로 실행됨)
- `-to_step write_bitstream` : 구현(opt/place/route/DRC/timing) 후 **비트스트림 생성까지** 한 번에 수행
- `PROGRESS != "100%"` 체크 : 실패해도 조용히 넘어가지 않도록 명시적으로 중단
- 결과 로그: `<project_dir>/basys3_led_basic.runs/synth_1/runme.log`, `.../impl_1/runme.log`

### 3-7. 결과 `.bit` 경로 출력

```tcl
set bit_candidates [glob -nocomplain [file join $project_dir "${project_name}.runs" "impl_1" "*.bit"]]
if {[llength $bit_candidates] > 0} {
    puts "INFO:Bitstream: [lindex $bit_candidates 0]"
} else {
    error "ERROR:Bitstream not found"
}
```

- Vivado는 기본적으로 `impl_1/<top>.bit` (= `led_basic.bit`)를 만듭니다.
- `glob`으로 실제 파일을 확인해 주므로 파일명이 바뀌어도 안전합니다.

---

## 4. 전체 스크립트 (주석 부여 버전)

실제 동작 파일은 주석 없이 동일한 로직입니다. 아래는 이해용 주석 버전입니다.

```tcl
# ---------- 1. 경로 ----------
set script_dir  [file dirname [file normalize [info script]]]
set project_name "basys3_led_basic"
set project_dir [file join $script_dir "${project_name}_prj"]
set src_dir     [file join $script_dir "src"]
file mkdir $src_dir

# ---------- 2. Verilog 생성 ----------
set v_file [file join $src_dir "led_basic.v"]
set fp [open $v_file "w"]
puts $fp {
`timescale 1ns / 1ps
module led_basic (
    output wire [15:0] led
);
    assign led[7:0]   = 8'b0101_0101;
    assign led[15:8]  = 8'b1000_0001;
endmodule
}
close $fp

# ---------- 3. XDC 생성 ----------
set xdc_file [file join $src_dir "basys3_led_basic.xdc"]
set fp [open $xdc_file "w"]
puts $fp {
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN V19 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN V13 IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
set_property -dict { PACKAGE_PIN V3  IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
set_property -dict { PACKAGE_PIN W3  IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
set_property -dict { PACKAGE_PIN U3  IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
set_property -dict { PACKAGE_PIN P3  IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
set_property -dict { PACKAGE_PIN N3  IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {led[15]}]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
}
close $fp

# ---------- 4. 프로젝트 ----------
create_project $project_name $project_dir -part xc7a35tcpg236-1 -force
set basys3_parts [lsort [get_board_parts -quiet -filter {NAME =~ "*basys3*"}]]
if {[llength $basys3_parts] > 0} {
    set_property board_part [lindex $basys3_parts end] [current_project]
}

# ---------- 5. 소스/제약/Top ----------
add_files -fileset sources_1 $v_file
add_files -fileset constrs_1 $xdc_file
set_property top led_basic [current_fileset]
update_compile_order -fileset sources_1

# ---------- 6. 빌드 ----------
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} { error "Synthesis failed" }

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} { error "Implementation failed" }

puts "INFO:Bitstream: [lindex [glob [file join $project_dir "${project_name}.runs" "impl_1" "*.bit"]] 0]"
```

---

## 5. 실행 방법

### 방법 A: 명령 프롬프트 / PowerShell (배치 모드, GUI 없음)

```powershell
& "C:\Xilinx\Vivado\2022.2\bin\vivado.bat" -mode batch -source "C:\Users\user\Desktop\build_basys3_led_basic.tcl"
```

로그를 따로 남기려면:

```powershell
& "C:\Xilinx\Vivado\2022.2\bin\vivado.bat" -mode batch `
    -source "C:\Users\user\Desktop\build_basys3_led_basic.tcl" `
    -log "C:\Users\user\Desktop\build.log" `
    -journal "C:\Users\user\Desktop\build.jou"
```

### 방법 B: Vivado GUI의 Tcl 콘솔

1. Vivado 실행 (프로젝트를 열지 않아도 됨)
2. 하단 **Tcl Console**에 입력:

```tcl
source C:/Users/user/Desktop/build_basys3_led_basic.tcl
```

> Windows 경로에서 백슬래시(`\`)는 이스케이프 문자로 처리될 수 있으므로 **슬래시(`/`) 또는 큰따옴표**를 사용하세요.
> 예: `source "C:\Users\user\Desktop\build_basys3_led_basic.tcl"`

### 방법 C: Tcl 셸에서 `vivado -mode tcl`

```tcl
vivado -mode tcl
source C:/Users/user/Desktop/build_basys3_led_basic.tcl
exit
```

---

## 6. 생성되는 파일 구조

```
C:\Users\user\Desktop\
├─ build_basys3_led_basic.tcl
├─ src\
│  ├─ led_basic.v
│  └─ basys3_led_basic.xdc
└─ basys3_led_basic_prj\
   ├─ basys3_led_basic.xpr
   └─ basys3_led_basic.runs\
      ├─ synth_1\  (led_basic.dcp, runme.log, ...)
      └─ impl_1\   (led_basic.bit, *.dcp, reports, runme.log)
```

최종 비트스트림: `basys3_led_basic_prj\basys3_led_basic.runs\impl_1\led_basic.bit` (약 2.2 MB)

---

## 7. 응용 / 수정 팁

- **이미 만든 `.v` / `.xdc`를 재사용할 때**: 3-2, 3-3 블록을 삭제하고 경로만 지정
  ```tcl
  set v_file  "C:/Users/user/Desktop/src/led_basic.v"
  set xdc_file "C:/Users/user/Desktop/src/basys3_led_basic.xdc"
  ```
- **다른 보드로 바꿀 때**: `-part` 값과 `set_property top`, XDC 핀 매핑, `get_board_parts` 필터만 변경
  - ZYBO: `-part xc7z010clg400-1`, 필터 `*zybo*`
- **한 번에 프로그래밍까지 하려면** (Hardware Manager, Basys3 USB 연결 후):
  ```tcl
  open_hw_manager
  connect_hw_server
  open_hw_target
  set_property PROGRAM.FILE $bit_path [lindex [get_hw_devices xc7a35t_0] 0]
  program_hw_devices [lindex [get_hw_devices xc7a35t_0] 0]
  close_hw_manager
  ```
- **클린 리빌드**: `-force` 옵션 때문에 스크립트를 다시 실행하면 프로젝트가 처음부터 다시 생성됩니다.
- **시뮬레이션 추가**: `add_files -fileset sim_1 testbench.v` 후 `launch_runs sim_1` (이 예제는 입력이 없어 TB 없이도 bit 생성 가능)

---

## 8. 자주 나오는 메시지 / 문제 해결

| 메시지 | 의미 | 조치 |
| --- | --- | --- |
| `WARNING: [Synth 8-3330] design has an empty top module` | 순수 조합논리라 레지스터/로직 셀이 없음 | 정상. OBUF 16개만 생성됨 |
| `WARNING: [Synth 8-3917] port led[x] driven by constant` | LED가 상수로 고정됨 | 의도된 동작이라 정상 |
| `WARNING: [Timing 38-313] no user specified timing constraints` | 클록/타이밍 제약 없음 | 이 예제는 클록이 없으므로 무시 가능 |
| `ERROR: [Board 49-71] board_part definition was not found` | 보드 파일 미설치/버전 불일치 | 스크립트처럼 `get_board_parts`로 동적 탐색하거나, `-part`만으로 진행 |
| `ERROR: [Board 49-71]` + `project's part property was set` | 위와 동일, 파트는 유효함 | `.bit` 생성에는 지장 없음 |
| `ERROR: ... top module not found` | `set_property top` 누락/오타 | 모듈명 확인 |
| `wait_on_run` 후 바로 다음 단계 실패 | `wait_on_run` 빠짐 | 반드시 대기 명령 추가 |
| `can't read "script_dir": no such variable` | `[info script]` 결과가 빈 값 | 절대 경로로 `-source` 실행 |

---

## 9. 참고

- 보드 파일 수동 설치: `Vivado_board_manual_update.md` (같은 폴더)
- 실제 빌드 스크립트: `build_basys3_led_basic.tcl` (같은 폴더)
- Vivado Tcl 명령 레퍼런스: Vivado 설치 후 `Help > Tcl Command Reference` 또는 `vivado -mode batch -command "help create_project"`
