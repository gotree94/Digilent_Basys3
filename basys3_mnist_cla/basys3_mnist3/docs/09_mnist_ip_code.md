# mnist_ip.c 코드 설명

## 1. 이 파일의 역할
HLS 의 **최상위(Top) 함수**입니다. 이 함수가 하나의 IP 가 되고, 매개변수와 반환값이 IP 의 접속 방식이 됩니다.
계산은 `mnist_core.c` 가 하고, 이 파일은 CPU 와 데이터를 주고받는 방법을 정합니다.

    MicroBlaze ──AXI4-Lite(s_axi_control)──┬─ img[784]    CPU 가 씀
                                           ├─ 제어/상태    start, done
                                           ├─ 반환값       인식 숫자
                                           └─ scores[10]  CPU 가 읽음
                                                  │
                                          mnist_infer() → mnist_argmax()

## 2. 함수 선언
    int mnist_ip(const int8_t img[N_IN], int8_t scores[N_OUT])

| 항목 | 방향 | 설명 |
|---|---|---|
| `img[784]` | 입력 | int8 영상. `pixel - 128` 로 바꾼 값. `const` 라 IP 는 읽기만 함 |
| `scores[10]` | 출력 | 숫자 0~9 의 점수 |
| 반환값 `int` | 출력 | 점수가 가장 큰 숫자 |

배열 크기를 `[N_IN]` 처럼 고정하는 이유는 HLS 가 내부 메모리 크기를 정해야 하기 때문입니다.
`int8_t *img` 처럼 쓰면 크기를 알 수 없습니다.

## 3. 인터페이스 지시어
    #pragma HLS INTERFACE s_axilite port=img
    #pragma HLS INTERFACE s_axilite port=scores
    #pragma HLS INTERFACE s_axilite port=return

| 대상 | 결과 |
|---|---|
| `port=img` | AXI4-Lite 주소 공간에 784바이트 메모리 생성 |
| `port=scores` | 같은 주소 공간에 10바이트 메모리 생성 |
| `port=return` | 시작·완료 제어 레지스터와 반환값 레지스터 생성 |

세 포트가 하나의 AXI4-Lite 접속(`s_axi_control`)으로 묶입니다.
Vivado 에서 선 하나만 연결하면 되고 Address Editor 에도 항목이 하나만 보입니다.

## 4. 함수 본문
    int8_t out[N_OUT];                   // IP 내부의 임시 버퍼
    mnist_infer(img, out);               // 추론
    COPY: for (int k = 0; k < N_OUT; k++)
        scores[k] = out[k];              // CPU 가 읽을 버퍼로 복사
    return mnist_argmax(out);            // 인식 숫자

`scores` 에 바로 계산하지 않고 `out` 을 거치는 이유: argmax 는 점수를 다시 읽어야 합니다.
외부에 보이는 출력 버퍼는 쓰기 전용으로 두고, 읽기는 내부 버퍼에서 하면 구조가 단순해집니다.
복사에는 10회 반복만 추가됩니다.

## 5. CPU 에서 사용하는 순서
Export RTL 때 생성되는 드라이버 함수를 `main_mb.c` 에서 호출합니다.

| 순서 | 드라이버 함수 | 하드웨어 동작 |
|---|---|---|
| 1 | `XMnist_ip_Initialize` | 장치 ID 로 기준 주소 설정 (한 번) |
| 2 | `XMnist_ip_Write_img_Bytes` | img 메모리에 784바이트 쓰기 |
| 3 | `XMnist_ip_Start` | 제어 레지스터의 ap_start = 1 |
| 4 | `XMnist_ip_IsDone` | ap_done 확인 (1 이 될 때까지 반복) |
| 5 | `XMnist_ip_Get_return` | 인식 숫자 읽기 |
| 6 | `XMnist_ip_Read_scores_Bytes` | 점수 10개 읽기 |

레지스터의 **정확한 오프셋**은 HLS 가 만든 `xmnist_ip_hw.h` 에 있습니다
(`solution1/impl/ip/drivers/` 아래). 주소를 직접 계산하지 말고 드라이버 함수를 사용하세요.
기준 주소는 Vivado Address Editor 에서 정합니다(예: `0x4002_0000`).

## 6. 확인할 것
| 단계 | 확인 |
|---|---|
| C Simulation | `mismatch 0 -> PASS` |
| C Synthesis | Interface 보고서에 `s_axi_control` 이 있는지 |
| C/RTL Cosimulation | Pass |
| 보드 | `match=1` (SW 와 점수 10개 일치) |

## 7. 확장할 때
데이터가 커지면(카메라 영상 등) AXI4-Lite 로 한 번씩 쓰는 방식은 느려집니다.
이때는 AXI4-Stream + DMA 또는 AXI4 Master 를 검토합니다. 현재 784바이트에서는 구조가 단순한 지금 방식이 적합합니다.
`hw_cyc` 에는 영상을 쓰는 시간이 포함되므로, 순수 계산 시간을 보려면 Start 와 IsDone 구간만 따로 측정합니다.
