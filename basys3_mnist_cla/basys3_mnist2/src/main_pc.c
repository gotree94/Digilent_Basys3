/* PC 검증용: int8 영상 파일을 읽어 출력 10개씩을 파일로 저장 */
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
