# 03. 정수 C 기준 모델

## 1. 왜 필요한가
TFLite 는 라이브러리 내부에서 계산하므로 HLS 로 옮길 수 없습니다.
**라이브러리 없이, 정수만으로, 같은 결과를 내는 코드**를 먼저 만들면
그 코드를 PC, MicroBlaze, HLS 에서 그대로 쓸 수 있습니다.

## 2. 실행
gcc 가 필요합니다. Windows + Anaconda 는 `conda activate mnist` 후 `python` 폴더에서 실행합니다(02_python.md 참고).

    python 04_verify.py

정상 출력:

    TFLite 정확도 : 0.9627
    C 모델 정확도 : 0.9627
    출력이 다른 영상 수: 0 / 10000

정확도만 같으면 안 되고 **다른 영상 수가 0** 이어야 합니다.

## 3. mnist_core.c 설명
### requant()
    total = 31 - shift
    (acc * mult + (1 << (total-1))) >> total
- `acc * mult` 는 32비트를 넘으므로 `int64_t` 로 형변환한 뒤 곱합니다. 빠뜨리면 큰 값에서만 틀립니다.
- `1 << (total-1)` 은 나누는 수의 절반으로, 버림 대신 반올림이 되게 합니다.

### clamp()
int8 범위를 넘지 않게 자릅니다. 1층은 하한을 `OUT1_ZP` 로 주어 ReLU 를 겸합니다.

### mnist_infer()
- 바깥 루프: 출력 뉴런, 안쪽 루프: 입력과 가중치의 곱-누산
- `(int32_t)in[i] - IN1_ZP` : 결과 범위가 0~255 라 int8 에 담을 수 없어 int32 로 계산
- `L1_MAC:` 같은 라벨은 HLS 보고서에서 루프를 알아보기 위한 이름입니다.
- `#pragma HLS PIPELINE II=1` 은 gcc 가 무시합니다. 그래서 파일 하나를 공용으로 씁니다.

### mnist_argmax()
가장 큰 값의 번호. 같은 값이면 앞 번호를 고릅니다(numpy argmax 와 동일).

## 4. main_pc.c
영상 784바이트를 읽고 출력 10바이트를 쓰기를 파일 끝까지 반복합니다.
비교는 파이썬이 담당하므로 C 코드는 단순하게 둡니다.

## 5. 연습 (권장)
- requant 의 반올림 항을 지우고 04 를 다시 실행해 불일치가 몇 장인지 확인
- N_HID 를 64 로 학습해 정확도와 MAC 수 비교 (01 모델 정의와 mnist_core.h 를 함께 수정)
