# 05. 이미지 처리 IP (64x64, Vitis HLS 2022.2)

Basys3의 제한된 BRAM 자원을 고려해 **64x64 그레이스케일 이미지**를 대상으로 하는 소형 이미지 처리 예제입니다.

## 목표
- 소형 이미지 버퍼를 BRAM에 매핑하는 방법 이해
- HLS에서 픽셀 루프/윈도우(3x3 Sobel) 구현
- 모드 선택형 영상처리 IP 구조 익히기

## 지원 모드
- `mode=0`: passthrough (원본)
- `mode=1`: invert (반전)
- `mode=2`: threshold (이진화, `thresh` 사용)
- `mode=3`: Sobel edge (3x3, L1 magnitude 근사)

## 파일
- `hls/imgproc.h/.cpp` : 이미지 처리 HLS IP
- `hls/tb_imgproc.cpp` : 합성 테스트 이미지 생성 + PGM 출력
- `hls/run_hls.tcl` : HLS 실행 Tcl
- `vitis/main.c` : BRAM에 테스트 패턴 쓰고 결과 읽는 펌웨어 예제

## 핵심 코드 설명

### 인터페이스
```cpp
#pragma HLS INTERFACE s_axilite port=return bundle=CTRL
#pragma HLS INTERFACE s_axilite port=mode   bundle=CTRL
#pragma HLS INTERFACE s_axilite port=thresh bundle=CTRL
#pragma HLS INTERFACE bram      port=in_img
#pragma HLS INTERFACE bram      port=out_img

#pragma HLS BIND_STORAGE variable=in_img  type=ram_1p impl=bram
#pragma HLS BIND_STORAGE variable=out_img type=ram_1p impl=bram
```

- `mode/thresh`는 MicroBlaze가 AXI-Lite로 설정
- `in_img/out_img`는 BRAM 인터페이스로 노출 (Vivado에서 BRAM/BRAM Controller와 연결)
- 64x64(4096 bytes) 버퍼 2개는 Basys3에서 실습 가능한 크기

### Sobel (3x3 윈도우)
```cpp
int gx = -p00 + p02 - 2*p10 + 2*p12 - p20 + p22;
int gy = -p00 - 2*p01 - p02 + p20 + 2*p21 + p22;
int mag = (gx < 0 ? -gx : gx) + (gy < 0 ? -gy : gy); // L1 근사
```
- 제곱근 대신 L1 근사(`|gx|+|gy|`)를 사용해 자원/복잡도를 줄임

## 실행 방법 (HLS)
1. `run_hls.tcl` 실행 또는 GUI에서 `imgproc` 프로젝트 생성
2. C Simulation 실행 시 `input.pgm`, `out_*.pgm` 생성됨
3. PGM 파일을 이미지 뷰어로 열어 결과 확인
4. C Synthesis / Export RTL 수행

## Vivado 연동 시 주의 (중요)
`bram` 인터페이스는 AXI-Lite 배열처럼 자동으로 단순 레지스터가 되지 않습니다. 일반적으로 다음 중 하나를 선택합니다.

1. **BRAM 인터페이스 유지**: AXI BRAM Controller + BRAM으로 연결 (학습용으로 명확)
2. **AXI-Lite 배열/레지스터 방식으로 변경**: 매우 작은 이미지에서만 가능 (64x64도 레지스터 수가 커질 수 있음)
3. **AXI4-Stream 방식으로 변경**: 라인버퍼 기반 실시간 영상처리에 적합 (난이도 상승)
4. **m_axi 방식으로 변경**: DDR/메모리 시스템이 있을 때 적합 (Basys3 기본 구성에는 부담)

Basys3에서는 **64x64 소형 버퍼 + BRAM 연결** 또는 **라인버퍼 + AXI-Stream**을 추천합니다.

## Vitis 펌웨어 포인트
- 입력 버퍼에 테스트 패턴/이미지 데이터 작성
- `mode`, `thresh` 레지스터 설정
- IP 실행(생성된 드라이버의 Start/Done 사용)
- 출력 버퍼 일부를 UART로 덤프하거나 체크섬 확인

## 확장 과제
- 라인버퍼(3줄) 기반으로 바꿔 BRAM 사용량 절감
- `axis` 입력/출력으로 연결해 VGA/카메라 파이프라인에 응용
- Gaussian blur, dilation/erosion 추가
- 64x64를 96x96/128x128로 늘릴 때 자원 변화 측정
