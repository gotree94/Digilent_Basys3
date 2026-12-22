# Xilinx(AMD) Vitis HLS 기본 코드 구조 및 문법 가이드

Vitis HLS(High-Level Synthesis)는 **C/C++ 코드를 FPGA 하드웨어 설계 언어(Verilog/VHDL)로 변환**해 주는 도구입니다. 일반 소프트웨어 프로그래밍과 달리 **병렬성, 메모리 대역폭, 클럭 주기, 하드웨어 자원(LUT, FF, BRAM, DSP)**을 고려해 코드를 작성해야 합니다.

---

## 1. HLS 기본 코드 구조

일반적으로 HLS 프로젝트는 크게 **커널(Top Function)**, **헤더 파일**, **테스트벤치(Testbench)**로 나뉩니다.

```cpp
// top_function.cpp
#include "top_function.h"

// Top Function: 하드웨어 모듈(IP)의 최상위 엔티티가 됩니다.
void my_accel(
    const data_t in_data[SIZE], // 입력 포트
    data_t out_data[SIZE]       // 출력 포트
) {
    // 1. 인터페이스(Interface) 설정 (하드웨어 핀/버스 결정)
    #pragma HLS INTERFACE s_axilite port=return bundle=CTRL
    #pragma HLS INTERFACE bram      port=in_data
    #pragma HLS INTERFACE bram      port=out_data

    // 2. 내부 로컬 버퍼(Local Buffer) 및 메모리 분할 설정
    data_t buf[SIZE];
    #pragma HLS ARRAY_PARTITION variable=buf cyclic factor=4 dim=1

    // 3. 연산 루프 및 최적화(Pipeline / Unroll) 설정
    LOOP_COMPUTE: for (int i = 0; i < SIZE; i++) {
        #pragma HLS PIPELINE II=1
        buf[i] = in_data[i] * 2;
        out_data[i] = buf[i] + 1;
    }
}
```

* **Top Function (`my_accel`):** FPGA 상의 하나의 하드웨어 블록(IP)이 됩니다. 함수 인자들은 외부와 연결되는 **하드웨어 포트(핀 또는 버스)**로 합성됩니다.
* **Loop Label (`LOOP_COMPUTE:`):** 루프에 이름을 붙여두면 합성 리포트(Synthesis Report)에서 지연 시간(Latency)과 자원 사용량을 쉽게 추적할 수 있습니다.
* **Testbench (`tb.cpp`):** `main()` 함수가 들어가는 C 시뮬레이션(C-Sim)용 코드입니다. **합성되지 않으며**, 커널의 기능적 정확성을 검증하는 데만 사용됩니다.

---

## 2. 임의 정밀도 데이터 타입 (Arbitrary Precision)

하드웨어에서는 32비트 `int`나 `float` 대신 **필요한 비트 수만큼만 선언**하면 LUT, FF, DSP 자원을 크게 아낄 수 있습니다.

| 헤더 파일 | 데이터 타입 | 설명 및 예시 |
| :--- | :--- | :--- |
| `<ap_int.h>` | `ap_int<W>`, `ap_uint<W>` | 부호 있는/없는 $W$비트 정수 (예: `ap_int<8>`, `ap_uint<12>`) |
| `<ap_fixed.h>` | `ap_fixed<W, I>`, `ap_ufixed<W, I>` | 전체 $W$비트 중 정수부 $I$비트를 가지는 고정소수점 (예: `ap_fixed<16, 4>`) |
| `<hls_stream.h>` | `hls::stream<T>` | FIFO(First-In, First-Out) 구조의 스트리밍 채널. 모듈 간 데이터 전달에 사용 |

> **참고:** `ap_fixed`를 사용하면 부동소수점(`float`) 연산기 대신 훨씬 작은 정수 연산기로 소수점 연산을 구현할 수 있습니다.

---

## 3. 핵심 HLS Pragma (지시어) 문법

`#pragma HLS ...`는 컴파일러에게 **"이 C++ 코드를 어떤 하드웨어 구조로 합성할지"** 지시하는 핵심 문법입니다.

### ① 인터페이스 (Interface)
함수 인자를 어떤 물리적 프로토콜로 연결할지 결정합니다.
* `#pragma HLS INTERFACE s_axilite port=<이름> bundle=<그룹>`
  * 제어 신호(`return`: 시작/완료)나 스칼라 파라미터, 작은 배열을 **AXI4-Lite** 레지스터로 연결합니다. CPU(ARM 등)에서 읽고 쓸 때 사용합니다.
* `#pragma HLS INTERFACE m_axi port=<이름> offset=slave bundle=<그룹>`
  * 대용량 데이터를 외부 **DDR 메모리(AXI4-Master)**에서 읽어올 때 사용합니다.
* `#pragma HLS INTERFACE bram port=<이름>`
  * 블록 RAM 인터페이스로 연결해 온칩 메모리와 직접 통신합니다.
* `#pragma HLS INTERFACE axis port=<이름>`
  * **AXI4-Stream** 인터페이스로, 주소 없이 데이터를 연속으로 흘려보낼 때 사용합니다.

### ② 루프 최적화 (Loop Optimization)
* `#pragma HLS PIPELINE II=<N>`
  * 루프를 파이프라이닝하여 매 $N$ 클럭마다 새로운 반복(Iteration)을 시작합니다.
  * **목표:** 보통 `II=1` (Initiation Interval = 1, 매 클럭마다 1개의 작업 처리)을 목표로 합니다.
* `#pragma HLS PIPELINE OFF`
  * 상위 루프에 자동 파이프라이닝이 걸리는 것을 막고, 내부 루프나 특정 구조를 제어할 때 사용합니다.
* `#pragma HLS UNROLL` (또는 `factor=<N>`)
  * 루프를 풀어서 하드웨어 연산기를 복사해 **병렬로 동시 실행**합니다.
  * 속도는 빨라지지만 DSP/LUT 자원 사용량이 크게 증가합니다.

### ③ 메모리 / 배열 최적화 (Array & Memory)
일반 배열은 기본적으로 1~2개의 포트만 가진 BRAM으로 합성되어, 여러 연산기가 동시에 접근하면 병목(II > 1)이 발생합니다.
* `#pragma HLS ARRAY_PARTITION variable=<배열> <타입> factor=<N> dim=<차원>`
  * 하나의 큰 배열을 여러 개의 작은 메모리나 레지스터로 쪼개어 **동시 접근 포트 수**를 늘립니다.
  * 타입 종류:
    * `complete`: 모든 원소를 개별 레지스터(FF)로 분할 (완전 병렬 접근 가능, 크기가 작을 때만 사용)
    * `block`: 배열을 연속된 블록 단위로 분할
    * `cyclic`: 원소를 번갈아 가며 여러 뱅크에 분산 저장
* `#pragma HLS BIND_STORAGE variable=<배열> type=<종류> impl=<구현>`
  * 배열을 어떤 물리적 메모리로 구현할지 지정합니다.
  * 예: `type=ram_1p impl=bram` (단일 포트 BRAM), `type=ram_2p impl=lutram` (분산 RAM).

### ④ 함수 및 데이터플로우 최적화 (Function & Task)
* `#pragma HLS INLINE`
  * 함수 호출 오버헤드를 없애고 호출하는 곳에 코드를 그대로 펼쳐 넣어 함께 최적화합니다. (이전 `requant_relu_to_int8`에서 사용됨)
* `#pragma HLS DATAFLOW`
  * 여러 함수나 루프가 순차적으로 실행되는 대신, 내부에 FIFO/Ping-pong 버퍼를 생성해 **작업(Task) 수준에서 병렬(파이프라인)로 실행**되게 합니다.

---

## 4. C++ 작성 시 하드웨어 관점의 주의사항

1. **동적 메모리 할당 금지:** `malloc`, `free`, `new`, `delete`는 하드웨어로 합성할 수 없습니다. 모든 배열 크기는 컴파일 타임에 상수로 고정되어야 합니다.
2. **재귀 함수 금지:** 스택 메모리를 동적으로 늘릴 수 없으므로 재귀 호출(Recursion)은 합성되지 않습니다.
3. **표준 라이브러리 제한:** `printf`, 파일 입출력(`fopen` 등)은 테스트벤치(C-Sim)에서만 사용할 수 있으며 Top Function 내부에는 넣을 수 없습니다.
4. **루프 경계 고정:** `for` 루프의 반복 횟수는 가능하면 상수로 고정해야 HLS 도구가 지연 시간(Latency)을 정확히 계산하고 언롤/파이프라인을 효과적으로 수행합니다.