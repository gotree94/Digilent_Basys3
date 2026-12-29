# 04. Vitis HLS 2022.2 로 IP 만들기

## 1. 소스 구조
| 파일 | 역할 |
|---|---|
| mnist_core.c/.h | 계산 (03 단계에서 검증한 그대로) |
| mnist_ip.c/.h | 최상위 함수. 인터페이스 선언 |
| model_weights.h | 가중치 ROM |
| tb_mnist_ip.c, test_vectors.h | 테스트벤치 |

## 2. mnist_ip.c 설명
    #pragma HLS INTERFACE s_axilite port=img      // 784바이트 입력 버퍼를 AXI4-Lite 주소에 배치
    #pragma HLS INTERFACE s_axilite port=scores   // 10개 점수 출력 버퍼
    #pragma HLS INTERFACE s_axilite port=return   // start/done 제어와 반환값(인식 숫자)
- AXI4-Lite 를 택한 이유: 데이터가 784바이트뿐이라 DMA, AXI-Stream 없이 충분하고 드라이버가 자동 생성됩니다.
- `out[]` 지역 배열을 두는 이유: AXI 쪽 출력 버퍼를 IP 내부에서 다시 읽지 않기 위해서입니다.

## 3. GUI 절차
1. **Vitis HLS 2022.2 실행 → Create Project**. 이름 `hls_mnist`. 경로에 한글·공백이 없게 합니다.
2. **Add Files**: `mnist_ip.c, mnist_ip.h, mnist_core.c, mnist_core.h, model_weights.h`
   **Top Function**: `mnist_ip`
3. **TestBench Files**: `tb_mnist_ip.c, test_vectors.h`
4. Solution: Clock Period `10` ns, Part `xc7a35tcpg236-1`, Flow Target **Vivado IP Flow Target**
5. **Run C Simulation** : C 코드로 실행. `mismatch 0 -> PASS` 확인
6. **Run C Synthesis** : RTL 생성
7. **Run C/RTL Cosimulation** : 생성된 RTL 을 같은 테스트벤치로 검증. `Pass` 확인
8. **Export RTL** : Format `Vivado IP (.zip)`. 결과는 `solution1/impl/ip`

명령줄로 하려면 **Vitis HLS 2022.2 Command Prompt** 를 열고 프로젝트 최상위 폴더에서 `vitis_hls -f vivado\run_hls.tcl` (IP 위치: `build/hls_mnist/solution1/impl/ip`)

### 주의: HLS 에 넣지 않는 파일
`main_mb.c`(Vitis 용), `main_pc.c`(PC 검증용)는 추가하지 않습니다.
`main_mb.c` 가 들어가면 `xparameters.h` 등을 찾지 못해 `clang compile failed` 오류가 납니다.
Explorer 에서 해당 파일을 **Remove File** 한 뒤 C Simulation 을 다시 실행합니다.

## 4. 합성 보고서 읽기
| 항목 | 확인할 것 |
|---|---|
| Timing Estimate | 10 ns 이하 |
| Latency (cycles) | MAC 이 25,408회이므로 II=1 이면 2만 5천~3만 사이클 정도 예상 |
| Loop II | L1_MAC, L2_MAC 이 1 인지 |
| BRAM | 가중치 W1 약 25KB + 입력 버퍼. 전체 50개(36Kb) 중 사용량 |
| DSP | 90개 중 사용량. 64비트 곱(requant)이 여러 개를 씀 |

표의 예상치는 계산으로 추정한 값이며, 실제 값은 보고서를 기준으로 하세요.

## 5. 지시어 의미
- **PIPELINE II=1** : 반복 하나가 끝나기를 기다리지 않고 매 클럭 다음 반복을 시작
- 속도를 더 올리려면 `UNROLL factor=4` 와 가중치·입력 배열의 `ARRAY_PARTITION cyclic factor=4` 를 함께 써야 합니다.
  메모리 포트가 부족하면 UNROLL 만으로는 빨라지지 않습니다. 먼저 기본형을 보드까지 완성한 뒤 시도하세요.
