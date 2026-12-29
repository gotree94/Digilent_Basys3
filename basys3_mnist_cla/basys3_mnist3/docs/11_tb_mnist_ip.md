# tb_mnist_ip.c 설명 : HLS 테스트벤치

## 1. 역할
HLS IP 의 최상위 함수 `mnist_ip()` 에 영상 20장을 넣고, 결과가 **TFLite 출력과 같은지** 검사합니다.
테스트벤치는 검사용이며 **하드웨어로 합성되지 않습니다.**

    test_vectors.h ── TV_IN ──→ mnist_ip() ──→ scores ──┐
                  └── TV_OUT (TFLite 정답) ─────────────┴→ 비교 → PASS / FAIL

## 2. 포함 파일
| 파일 | 내용 |
|---|---|
| stdio.h | printf |
| mnist_ip.h | 검사 대상 함수 선언, N_IN, N_OUT |
| test_vectors.h | 03_export_weights.py 가 만든 입력과 정답 |

| 이름 | 크기 | 의미 |
|---|---|---|
| N_VEC | 20 | 테스트 영상 수 |
| TV_IN | 20 × 784 | int8 입력 영상 |
| TV_OUT | 20 × 10 | TFLite 가 출력한 점수 |
| TV_LABEL | 20 | 사람이 붙인 정답 숫자 |

## 3. 코드 설명
| 코드 | 설명 |
|---|---|
| `int errors = 0, correct = 0;` | 불일치 점수 개수, 정답을 맞힌 영상 수 |
| `for (n ...)` | 영상 20장 반복 |
| `int8_t scores[N_OUT];` | IP 가 점수를 써 넣는 배열 |
| `&TV_IN[n * N_IN]` | n 번째 영상의 시작 주소 (영상 하나가 784바이트) |
| `pred = mnist_ip(...)` | 검사 대상 호출. 반환값은 인식 숫자 |
| `scores[k] != TV_OUT[n * N_OUT + k]` | 점수 10개를 **하나씩** 비교 |
| `pred == TV_LABEL[n]` | 인식 정확도 계산 |
| `return errors ? 1 : 0;` | 0 이면 통과, 1 이면 실패 |

## 4. 두 가지 판정의 차이
| 항목 | 비교 대상 | PASS 판정에 |
|---|---|---|
| mismatch | IP 출력 ↔ TFLite 출력 | **사용** |
| correct | IP 예측 ↔ 실제 정답 | 사용하지 않음 (참고) |

테스트벤치의 목적은 **하드웨어로 옮기면서 계산이 달라지지 않았는지** 확인하는 것입니다.
모델이 숫자를 틀려도 TFLite 도 똑같이 틀렸다면 IP 는 정상입니다.

## 5. 반환값이 중요한 이유
Vitis HLS 는 `main()` 의 반환값으로 성공 여부를 판단합니다.
0 이 아니면 C Simulation 과 C/RTL Cosimulation 이 실패로 처리됩니다.
printf 의 "FAIL" 문구만으로는 도구가 실패를 알 수 없습니다.

## 6. 같은 코드가 두 번 사용됨
| 단계 | mnist_ip() 의 실체 | 확인하는 것 |
|---|---|---|
| Run C Simulation | C 코드 | 알고리즘과 테스트 데이터 |
| Run C/RTL Cosimulation | 합성된 RTL (시뮬레이터) | 합성 결과가 C 와 같은지 |

HLS 프로젝트에서는 이 파일과 `test_vectors.h` 를 **Test Bench** 항목에 추가합니다.

## 7. 정상 출력
    vec  0: pred=7 label=7
    ...
    correct ../20, mismatch 0 -> PASS

## 8. FAIL 일 때 확인
1. `model_weights.h` 와 `test_vectors.h` 가 **같은 03 실행**에서 만들어졌는지 확인
2. `04_verify.py` 의 불일치가 0 인지 확인
3. C Simulation 은 통과하고 Cosimulation 만 실패하면 HLS 지시어와 인터페이스를 확인

## 9. 연습
- `TV_OUT` 비교 전에 `scores[0]` 에 1 을 더해 FAIL 이 나오는지 확인하면, 테스트벤치가 오류를 잡는지 검증할 수 있습니다(확인 후 원복).
