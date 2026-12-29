# 06. Vitis 2022.2 : MicroBlaze 응용과 실행

## 1. 프로젝트 만들기
1. Vivado **Tools → Launch Vitis IDE**, 작업 폴더 지정
2. **Create Application Project** → *Create a new platform from hardware (XSA)* → XSA 선택
3. 프로세서 `microblaze_0`, OS `standalone`, 템플릿 **Empty Application (C)**
4. 앱의 `src` 우클릭 → Import Sources → `main_mb.c, mnist_core.c, mnist_core.h, model_weights.h`
5. `lscript.ld` 를 열어 Stack `0x1000`, Heap `0x400`

## 2. main_mb.c 설명
| 부분 | 설명 |
|---|---|
| `USE_HW_IP` | 0: SW 만. 1: SW 와 HW 를 모두 실행해 비교 |
| `recv_image()` | 헤더 `AA 55` 를 찾은 뒤 784바이트 수신. 중간에 어긋나도 다음 헤더에서 복구 |
| `rx() - 128` | 픽셀 0~255 → int8 (입력 zero point -128) |
| `timer_start/stop` | AXI Timer 로 클럭 수 측정. 100MHz 이므로 100 사이클 = 1µs |
| `Write_img_Bytes` | 입력 영상을 IP 내부 버퍼에 쓰기 |
| `Start / IsDone` | 시작시키고 끝날 때까지 폴링 |
| `Get_return` | mnist_ip() 의 반환값 = 인식 숫자 |
| `Read_scores_Bytes` | 점수 10개를 읽어 SW 와 비교 |
| `1u << 숫자` | 숫자 n 을 인식하면 LED n 이 켜짐 |

`XMnist_ip_*` 함수는 HLS 가 Export 때 자동 생성한 드라이버입니다.
`XPAR_...` 이름은 BSP 의 `xparameters.h` 에서 확인하세요. 인스턴스 이름이 다르면 매크로 이름도 다릅니다.

### 7세그먼트 표시
`show_digit()` 가 DATA 에 숫자를, CTRL 에 `0x01` 을 써서 오른쪽 끝 자리에 표시합니다.
시작할 때는 CTRL=0 으로 꺼 둡니다.
`xparameters.h` 에 `XPAR_AXI_SEVENSEG_0_BASEADDR` 가 없으면 `0x44A00000` 을 사용하므로,
Address Editor 의 주소가 다르면 `SEG_BASE` 를 고치세요.

### 헤더와 XPAR 정의가 안 보일 때
`xparameters.h`, `xgpio.h` 등은 Vitis 가 XSA 로 플랫폼을 빌드해야 생깁니다.
비트스트림 → Export Hardware → Update Hardware Specification → 플랫폼 Build → 앱 Build.
이름이 다르면 `xparameters.h` 에서 `XPAR_` 를 검색해 코드를 맞춥니다.

## 3. 1차 실행 : SW 추론 (`USE_HW_IP 0`)
1. Project → Build (Release, -O2 권장)
2. 보드 USB 연결, 전원 ON
3. 앱 우클릭 → **Run As → Launch Hardware**
4. 시리얼 터미널(115200 8N1)에서 `MNIST ready` 확인
5. **터미널을 닫습니다.** COM 포트는 한 프로그램만 열 수 있습니다.
6. **Anaconda Prompt** 에서 프로젝트 폴더로 이동한 뒤:

       conda activate mnist
       cd python
       python 05_uart_send.py COM5 --index 0 --count 10

예상 형식: `[0] 정답=7 보드 응답: sw=7 sw_cyc=...`
(`MNIST ready` 를 못 봐도 05 는 동작합니다.)

```
실행 결과 로그
(mnist) C:\Users\user\Desktop\basys3_mnist3\python>python 05_uart_send.py COM5 --index 0 --count 10
WARNING: All log messages before absl::InitializeLog() is called are written to STDERR
I0000 00:00:1798510892.362398     388 port.cc:153] oneDNN custom operations are on. You may see slightly different numerical results due to floating-point round-off errors from different computation orders. To turn them off, set the environment variable `TF_ENABLE_ONEDNN_OPTS=0`.
WARNING: All log messages before absl::InitializeLog() is called are written to STDERR
I0000 00:00:1798510894.589111     388 port.cc:153] oneDNN custom operations are on. You may see slightly different numerical results due to floating-point round-off errors from different computation orders. To turn them off, set the environment variable `TF_ENABLE_ONEDNN_OPTS=0`.




      %@@@@@########*:
            : :::: @@=
                  @@-
                :@@:
                %@:
              :@@:
             #@%.
           .%@=
          :@@@:
          =@%
[0] 정답=7 보드 응답: sw=7 sw_cyc=1049360


         *@@@@@@%.
       :@@%.   %@+
        .     %@@:
            :@@@:
           *@@*
          #@@+
         #@@+
        @@@
        @@@@@@@@*+*@@@@@@@=
         ====*@@@*==.


[1] 정답=2 보드 응답: sw=2 sw_cyc=1049368


                .@=
                +@
               -@:
              .@%
              +@-
             =@*
             @%
            +@+
           :@@:
           %@=


[2] 정답=1 보드 응답: sw=1 sw_cyc=1049352


             +@#.
            #@@@=
          @@@@@@@@%.
        :%@@@@+-:+@@=
       .@@@#      =@@@.
       .@@        .#@@*
       %@@       :@@@%.
       %@@     #%@@@#
       =@@@@@@@@@@@+
        :+@@@@@@=


[3] 정답=0 보드 응답: sw=0 sw_cyc=1049357



          =@       +*
         :@+       =@
        *@:        @@
       *@=       .@@:
       @*        *@*
       *@#----+*#@@=
         .----  *@@
                +@@
                +@@
                *:

[4] 정답=4 보드 응답: sw=4 sw_cyc=1049357



                %@@
               #@@:
              +@@#
             :@@@
             *@@.
            -@@*
           .@@%
           =@@
           %@#
           .*=

[5] 정답=1 보드 응답: sw=1 sw_cyc=1049354



         @@*         %@.
       :@@         .@*
      *@#         =@*
      *@@#*::::+#@@*
        :+@@+++.@@*
               *@:
              *@*
             =@@
             %@*-#*
             :#+

[6] 정답=4 보드 응답: sw=4 sw_cyc=1049359



            +#
         .@@@@*
        .@@%#@@@@
        -@-   #@@#
        -@%.-*@@@@.
         :@@@+  +@%.
                 -@%
                  .@@.
                    %@.
                     #@.

[7] 정답=9 보드 응답: sw=9 sw_cyc=1049361


                  ... +-.
            .+@@@@@@@@@@@
         +: :@%@*=:
       *@+
     -@%.
     @@@=.
     +@@@@@@@@@@@@*
         ::#@@@@@@@*
           .@@@#@@@+
             #@@%+


[8] 정답=5 보드 응답: sw=5 sw_cyc=1049363




           .+@@@@@@@%+
        +@@@#+   #.#@%@
      :@@%:     .=%@@@*
       *@@@@@@@@@@@@*
              *@@@-
            -@@@%
           +@@@:
          %@@%
         %@@+
         =@=
[9] 정답=9 보드 응답: sw=9 sw_cyc=1049361
```

## 4. 2차 실행 : HW IP (`USE_HW_IP 1`)
값을 1 로 바꾸고 다시 빌드·실행합니다. 확인할 것:

    sw=7 hw=7 match=1 sw_cyc=... hw_cyc=...

- `match=1` : 점수 10개가 모두 같음
- 가속비 = sw_cyc / hw_cyc. hw_cyc 에는 영상 쓰기 시간이 포함됩니다.
- 같은 최적화 옵션에서 비교해야 의미가 있습니다.

```
(mnist) C:\Users\user\Desktop\basys3_mnist3\python>python 05_uart_send.py COM5 --index 0 --count 10
WARNING: All log messages before absl::InitializeLog() is called are written to STDERR
I0000 00:00:1798511379.955665   10864 port.cc:153] oneDNN custom operations are on. You may see slightly different numerical results due to floating-point round-off errors from different computation orders. To turn them off, set the environment variable `TF_ENABLE_ONEDNN_OPTS=0`.
WARNING: All log messages before absl::InitializeLog() is called are written to STDERR
I0000 00:00:1798511382.161779   10864 port.cc:153] oneDNN custom operations are on. You may see slightly different numerical results due to floating-point round-off errors from different computation orders. To turn them off, set the environment variable `TF_ENABLE_ONEDNN_OPTS=0`.




      %@@@@@########*:
            : :::: @@=
                  @@-
                :@@:
                %@:
              :@@:
             #@%.
           .%@=
          :@@@:
          =@%
[0] 정답=7 보드 응답: sw=7 hw=7 match=1 sw_cyc=1049360 hw_cyc=45018


         *@@@@@@%.
       :@@%.   %@+
        .     %@@:
            :@@@:
           *@@*
          #@@+
         #@@+
        @@@
        @@@@@@@@*+*@@@@@@@=
         ====*@@@*==.


[1] 정답=2 보드 응답: sw=2 hw=2 match=1 sw_cyc=1049368 hw_cyc=45018


                .@=
                +@
               -@:
              .@%
              +@-
             =@*
             @%
            +@+
           :@@:
           %@=


[2] 정답=1 보드 응답: sw=1 hw=1 match=1 sw_cyc=1049352 hw_cyc=45018


             +@#.
            #@@@=
          @@@@@@@@%.
        :%@@@@+-:+@@=
       .@@@#      =@@@.
       .@@        .#@@*
       %@@       :@@@%.
       %@@     #%@@@#
       =@@@@@@@@@@@+
        :+@@@@@@=


[3] 정답=0 보드 응답: sw=0 hw=0 match=1 sw_cyc=1049357 hw_cyc=45018



          =@       +*
         :@+       =@
        *@:        @@
       *@=       .@@:
       @*        *@*
       *@#----+*#@@=
         .----  *@@
                +@@
                +@@
                *:

[4] 정답=4 보드 응답: sw=4 hw=4 match=1 sw_cyc=1049357 hw_cyc=45018



                %@@
               #@@:
              +@@#
             :@@@
             *@@.
            -@@*
           .@@%
           =@@
           %@#
           .*=

[5] 정답=1 보드 응답: sw=1 hw=1 match=1 sw_cyc=1049354 hw_cyc=45018



         @@*         %@.
       :@@         .@*
      *@#         =@*
      *@@#*::::+#@@*
        :+@@+++.@@*
               *@:
              *@*
             =@@
             %@*-#*
             :#+

[6] 정답=4 보드 응답: sw=4 hw=4 match=1 sw_cyc=1049359 hw_cyc=45018



            +#
         .@@@@*
        .@@%#@@@@
        -@-   #@@#
        -@%.-*@@@@.
         :@@@+  +@%.
                 -@%
                  .@@.
                    %@.
                     #@.

[7] 정답=9 보드 응답: sw=9 hw=9 match=1 sw_cyc=1049361 hw_cyc=45018


                  ... +-.
            .+@@@@@@@@@@@
         +: :@%@*=:
       *@+
     -@%.
     @@@=.
     +@@@@@@@@@@@@*
         ::#@@@@@@@*
           .@@@#@@@+
             #@@%+


[8] 정답=5 보드 응답: sw=5 hw=5 match=1 sw_cyc=1049363 hw_cyc=45018




           .+@@@@@@@%+
        +@@@#+   #.#@%@
      :@@%:     .=%@@@*
       *@@@@@@@@@@@@*
              *@@@-
            -@@@%
           +@@@:
          %@@%
         %@@+
         =@=
[9] 정답=9 보드 응답: sw=9 hw=9 match=1 sw_cyc=1049361 hw_cyc=45018
```

## 5. 05_uart_send.py 설명
- `load_png` : 흰 바탕이면 반전 → 글자만 잘라 20x20 이내로 줄임 → 28x28 중앙 배치.
  MNIST 학습 데이터와 형식을 맞추지 않으면 정확도가 크게 떨어집니다.
- `send` : 헤더 2바이트 + 픽셀 784바이트 전송 후 한 줄 응답 수신
- `show` : 보낸 영상을 문자로 표시해 눈으로 확인

직접 쓴 글씨(`mnist` 환경의 `python` 폴더에서): `python 05_uart_send.py COM5 --image my_digit.png`

![](preview.png)<br>
![](digit_0.png)<br>
![](digit_1.png)<br>
![](digit_2.png)<br>
![](digit_3.png)<br>
![](digit_4.png)<br>
![](digit_5.png)<br>
![](digit_6.png)<br>
![](digit_7.png)<br>
![](digit_8.png)<br>
![](digit_9.png)<br>




