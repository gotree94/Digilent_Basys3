# main_pc.c

## 역할
PC 환경에서 `mnist_core`를 이용해 **배치 추론 파일 변환**을 수행하는 간단한 실행 프로그램이다.

## 코드 내용
```c
/* PC 검증용: int8 영상 파일을 읽어 출력 10개씩을 파일로 쓴다 */
#include <stdio.h>
#include "mnist_core.h"

int main(int argc, char **argv)
{
    if (argc != 3) { printf("usage: mnist_pc in.bin out.bin\n"); return 1; }
    FILE *fi = fopen(argv[1], "rb"), *fo = fopen(argv[2], "wb");
    if (!fi || !fo) { perror("open"); return 1; }
    int8_t in[N_IN], out[N_OUT];
    while (fread(in, 1, N_IN, fi) == N_IN) {
        mnist_infer(in, out);
        fwrite(out, 1, N_OUT, fo);
    }
    fclose(fi);
    fclose(fo);
    return 0;
}
```

## 상세 설명

### 사용법
```bash
mnist_pc in.bin out.bin
```
- 인자 2개(`입력파일`, `출력파일`)가 아니면 usage 출력 후 종료.

### 입출력 형식
- 입력(`in.bin`): int8 이미지가 연속 저장된 바이너리
  - 1샘플 = `N_IN`(784) 바이트
- 출력(`out.bin`): 각 샘플의 추론 점수
  - 1샘플 = `N_OUT`(10) 바이트

### 처리 루프
- `fread`가 정확히 784바이트를 읽은 경우에만 1회 추론 수행
- `mnist_infer(in, out)` 호출
- 결과 10바이트를 `fwrite`로 기록
- EOF 또는 남은 바이트가 784 미만이면 루프 종료

### 특징/제한
- 매우 단순한 스트리밍 배치 처리기(전처리/헤더 파싱 없음).
- 파일 열기 실패 시 `perror("open")` 출력.
- 입력 파일 크기가 784의 배수가 아니면 마지막 불완전 샘플은 무시된다.
- 출력은 확률/라벨이 아니라 **int8 점수 벡터**다(라벨이 필요하면 별도 argmax 후처리 필요).
