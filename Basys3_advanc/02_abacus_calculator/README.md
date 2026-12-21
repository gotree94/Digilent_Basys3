# 02. Abacus Calculator (스위치 사칙연산 계산기)

Basys3의 슬라이드 스위치와 버튼을 이용해 **8비트 정수 사칙연산**을 수행하고 결과를 7세그먼트에 표시하는 프로젝트입니다.  
원본 Digilent `Basys-3-Abacus` 데모를 학습용으로 정리했습니다.

## 프로젝트 목표
- 스위치를 이용해 두 개의 8비트 입력값(A, B)을 설정한다.
- 버튼으로 연산 종류(+, -, ×, ÷/나머지)를 선택한다.
- 이진 결과를 BCD로 변환해 7세그먼트에 표시한다.
- (일부 결과) 스크롤 표시 모듈을 사용해 자리 수를 순환 표시한다.

## 사용 주변장치
- `SW[15:8]` : 입력 A (8-bit)
- `SW[7:0]`  : 입력 B (8-bit)
- `BTN`      : 연산 선택
  - `btnC` : 기본/클리어 성격(모듈별 사용)
  - `btnU` : 뺄셈(차)
  - `btnD` : 곱셈(곱)
  - `btnR` : 나눗셈 몫(Quotient)
  - `btnL` : 나눗셈 나머지(Remainder)
- `LED[15:0]` : 스위치 상태 표시
- `7-Segment` : 연산 결과 표시

## 파일 구성 (`src/`)
- `Basys3_Abacus_Top.v` : 최상위 모듈 (입력/연산/표시 연결)
- `Adder_Subtractor.v` : 덧셈/뺄셈기
- `multi_4_4_pp0~3.v` : 곱셈용 부분곱(Partial Product) 모듈 4개
- `Divider.v` : 나눗셈(몫/나머지) 모듈
- `Binary_to_BCD_B_bcdout.v` : 일반 결과(합/차/곱)용 BCD 변환
- `Binary_to_BCD_B1_bcdout1.v` : 몫(Quotient)용 BCD 변환
- `Binary_to_BCD_B2_bcdout2.v` : 나머지(Remainder)용 BCD 변환
- `Segment_Scroll.v` : 일반 결과 스크롤 표시
- `Display_QU.v` : 몫 결과 표시/스크롤
- `Display_REM.v` : 나머지 결과 표시/스크롤
- `Seg_7_Display.v` : 7세그먼트 멀티플렉싱 디코더

## 동작 개요

### 1) 입력과 기본 표시
- `led[15:0] = sw[15:0]` 로 스위치 상태를 LED에 그대로 보여줍니다.
- Top 모듈은 현재 버튼 상태에 따라 어떤 연산 결과를 BCD/디스플레이 경로로 보낼지 선택합니다.

### 2) 덧셈/뺄셈 (`Adder_Subtractor.v`)
- `cin=0`이면 덧셈(`sum`)
- `cin=1`이면 뺄셈(`diff`) 수행
- 이 프로젝트에서는 `btnU`가 뺄셈 모드 선택에 관여합니다.

### 3) 곱셈 (Partial Product 방식)
- 8비트 × 8비트 곱셈을 4x4 부분곱 4개(`pp0~pp3`)로 나눠 계산한 뒤 합칩니다.
- 교육적으로는 "큰 곱셈을 작은 곱셈 블록으로 분해"하는 구조를 보기 좋습니다.

### 4) 나눗셈 (`Divider.v`)
- `div`(피제수), `dvr`(제수) 입력으로 몫(`quotient`)과 나머지(`remainder`)를 계산합니다.
- 버튼 `btnR`/`btnL`로 몫/나머지 표시를 선택합니다.

### 5) 이진수 → BCD 변환
7세그먼트에 10진수처럼 보여주기 위해 이진 결과를 BCD로 변환합니다.
- 일반 결과: `bin_to_decimal`
- 몫: `BIN_DEC1`
- 나머지: `BIN_DEC2`

### 6) 7세그먼트 표시/스크롤
`seg7decimal` 모듈이 4자리 표시를 빠르게 스캔하며 출력합니다.
- `an`(자리 선택) active-low
- `seg`(세그먼트) active-low
- `dp`는 이 모듈에서 꺼짐(`assign dp = 1;`)

## 핵심 코드 해설

### `Basys3_Abacus_Top.v` - 버튼에 따른 결과 선택
```verilog
// 뺄셈 결과가 음수가 될 수 있으므로 A<B일 때 2의 보수 형태를 사용
if ((btnU == 1) && (sw[15:8] <= sw[7:0])) begin
    B = twoC_diff[7:0];                 // 음수 크기(보수) 표시용 데이터
    x[15:12] = 'hA;                     // 특수 문자(대시/기호 용도) 자리
    x[11:8]  = scroll_dataout[11:8];
    x[7:4]   = scroll_dataout[7:4];
    x[3:0]   = scroll_dataout[3:0];
end
else if ((btnU == 1) && (sw[15:8] >= sw[7:0])) begin
    B = diff[7:0];                      // 양수 차
    ...
end
else if (btnD == 1) begin
    B = Product[15:0];                  // 곱셈 결과
    ...
end
else if (btnR == 1) begin
    B1 = QU[7:0];                       // 몫
    ...
end
else if (btnL == 1) begin
    B2 = REM[7:0];                      // 나머지
    ...
end
else begin
    B = {cout, sum[7:0]};               // 기본(덧셈)
    ...
end
```

### `Adder_Subtractor.v` - 한 모듈에서 + / - 처리
```verilog
always @ (posedge clk) begin
    c[0] = cin;
    if (cin == 0) begin
        // 덧셈: sum = a ^ b ^ carry
        for (i = 0; i <= 7; i = i + 1) begin
            sum[i]   = a[i] ^ b[i] ^ c[i];
            c[i+1]   = (a[i]&b[i]) | (a[i]&c[i]) | (b[i]&c[i]);
        end
    end
    else if (cin == 1) begin
        // 뺄셈: a + (~b) + 1 (2의 보수 방식)
        for (i = 0; i < 8; i = i + 1) begin
            diff[i]  = a[i] ^ (~b[i]) ^ c[i];
            c[i+1]   = (a[i]&(~b[i])) | (a[i]&c[i]) | ((~b[i])&c[i]);
        end
    end
    cout = c[8];
end
```

### `Binary_to_BCD_B_bcdout.v` - Shift-Add-3 알고리즘
```verilog
// 이진수 B를 BCD로 변환하는 대표적인 알고리즘
// 1) z 레지스터에 입력 이진수를 배치
// 2) 각 BCD 니블이 5 이상이면 +3 보정
// 3) 왼쪽으로 1비트 시프트
// 4) 이를 반복하면 10진 자릿수(BCD)가 만들어짐
repeat (13) begin
    if (z[19:16] > 4) z[19:16] = z[19:16] + 3;
    if (z[23:20] > 4) z[23:20] = z[23:20] + 3;
    ...
    z[35:1] = z[34:0]; // shift left
end
bcdout = z[35:16];
```

### `Seg_7_Display.v` - 7세그먼트 스캔
```verilog
// clk 분주 카운터(clkdiv)의 상위 비트로 표시 자리 선택
assign s = clkdiv[19:18];

// 선택된 자리에 해당하는 4비트 숫자를 digit로 선택
case (s)
    0: digit = x[3:0];
    1: digit = x[7:4];
    2: digit = x[11:8];
    3: digit = x[15:12];
endcase
```

## 따라하기 실습 (Vivado)

1. `src/`의 모든 `.v` 파일 추가
2. `constr/basys3_abacus.xdc` 추가
3. Top 모듈을 `Basys3_Abacus_Top`으로 설정
4. (선택) `sim/tb_basys3_abacus_top.v`로 파형 확인
5. Bitstream 생성 후 Basys3에 다운로드

### 보드에서 확인
1. `SW7:0`에 B, `SW15:8`에 A 입력
2. 기본 상태에서 합 확인
3. `btnU` 눌러 차 확인
4. `btnD` 눌러 곱 확인
5. `btnR` / `btnL`로 몫/나머지 확인

## 학습 시 주의 포인트
- 이 프로젝트는 원본 데모 구조를 유지하므로, 일부 모듈은 **교육용으로 단순화된 형태가 아닐 수 있습니다**.
- `Divider.v`, `Segment_Scroll*.v` 등은 동작 이해 후 본인 스타일로 리팩터링해 보는 것을 추천합니다.
- `Adder_Subtractor.v`는 조합논리로 바꾸는 실습(클럭 제거, 민감도 리스트 개선)을 해보면 좋습니다.

## 확장 실습 아이디어
- 연산 결과를 LED에도 2진수로 동시에 표시
- 음수 표시 형식을 `-` + 절대값 형태로 명확히 개선
- 곱셈/나눗셈 모듈을 파라미터화하여 재사용 가능한 형태로 리팩터링
- 연산 오버플로우/0으로 나누기 예외 처리 추가
