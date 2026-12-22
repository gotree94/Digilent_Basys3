# 06. 디버깅 및 단계별 검증

## 1. Python 단계

- MNIST 다운로드 파일이 존재하는가?
- `model_float.npz`가 생성되는가?
- `quant_meta.json`의 accuracy가 합리적인가?
- `weights_int8.h`와 `weights_scale.h`의 수정 시간이 모델보다 늦은가?

## 2. HLS C Simulation

실패하면 아래 순서로 확인합니다.

1. include 경로에 `hls/src`가 포함되었는가?
2. 양자화 헤더가 존재하는가?
3. Top function이 `mnist_mlp`인가?
4. TB include 경로에 `hls/tb`가 있는가?
5. `image` 배열 길이가 784인가?

## 3. HLS synthesis

- Part가 `xc7a35tcpg236-1`인가?
- Clock이 10 ns인가?
- INT64 곱셈/시프트로 DSP/LUT가 과도하게 증가하지 않았는가?
- latency와 initiation interval을 report에서 확인했는가?

## 4. Vivado 연결 문제

| 증상 | 우선 확인 |
|---|---|
| HLS IP가 Catalog에 없음 | IP Repository 경로와 component.xml |
| Validate Design 오류 | AXI clock/reset, 미연결 인터페이스 |
| BRAM 폭 mismatch | HLS ap_memory width와 BRAM port width |
| 결과가 항상 0 | HLS start/done, result offset, image BRAM address |
| 예측이 엉뚱함 | BRAM byte ordering, read latency, scale header |
| UART 무응답 | RX/TX 핀, XDC, baud, UARTLite clock |

## 5. 권장 디버깅 순서

1. HLS C simulation에서 단일 샘플 결과 확인
2. HLS RTL co-simulation으로 ap_memory timing 확인
3. Vivado에서 MicroBlaze/UART만 먼저 구동해 `READY` 확인
4. CPU가 BRAM에 쓴 784바이트를 ILA 또는 VIO로 확인
5. HLS start/done 신호 확인
6. HLS 결과 레지스터 읽기
7. PC에서 같은 이미지의 예측 결과 비교

## 6. 성공의 정의

단순히 bitstream이 생성된 것이 최종 성공은 아닙니다. 같은 784-byte 입력에 대해 Python quantized model과 FPGA 결과가 일치하는지 확인해야 합니다. 처음에는 5개 샘플, 이후 100개, 마지막으로 전체 test set을 전송해 비교하세요.

## 7. 현실적인 리스크

- Basys3의 BRAM 용량은 제한적이므로 MicroBlaze local memory와 image buffer, HLS 내부 메모리 사용량을 함께 확인해야 합니다.
- HLS `ap_memory`와 Block Memory Generator의 synchronous read latency가 일치해야 합니다.
- AXI BRAM Controller byte-write 동작은 데이터 폭/byte enable 설정에 영향을 받습니다.
- UART 수신을 blocking으로 처리하면 FIFO overflow 가능성이 있으므로 실제 통신을 확인하세요.
- 정확도는 학습 seed와 양자화 방식에 따라 달라집니다.
