/* HLS 테스트벤치: TFLite 기준 출력과 비교. 반환값 0 이면 PASS */
#include <stdio.h>
#include "mnist_ip.h"
#include "test_vectors.h"

int main(void)
{
    int errors = 0, correct = 0;
    for (int n = 0; n < N_VEC; n++) {
        int8_t scores[N_OUT];
        int pred = mnist_ip(&TV_IN[n * N_IN], scores);
        for (int k = 0; k < N_OUT; k++)
            if (scores[k] != TV_OUT[n * N_OUT + k]) errors++;
        if (pred == TV_LABEL[n]) correct++;
        printf("vec %2d: pred=%d label=%d\n", n, pred, TV_LABEL[n]);
    }
    printf("correct %d/%d, mismatch %d -> %s\n",
           correct, N_VEC, errors, errors ? "FAIL" : "PASS");
    return errors ? 1 : 0;
}
