`timescale 1ns / 1ps
// PS2Receiver 기본 테스트벤치 (학습용)
// - PS/2 11비트 프레임(Start, 8 Data LSB-first, Parity, Stop)을 생성
// - 디바운서(COUNT_MAX=19)를 통과하도록 충분히 느린 클럭으로 구동
//
// 주의: 실제 키보드 타이밍과 다르며, RTL 동작 확인용 단순 TB입니다.

module tb_ps2receiver;
    reg clk;
    reg kclk;
    reg kdata;
    wire [15:0] keycode;
    wire oflag;

    PS2Receiver dut (
        .clk(clk),
        .kclk(kclk),
        .kdata(kdata),
        .keycode(keycode),
        .oflag(oflag)
    );

    // 50MHz clk (top에서 분주된 CLK50MHZ와 유사)
    always #10 clk = ~clk;

    // PS/2 1비트 전송 태스크
    // kclk는 느리게 토글하고, 데이터는 kclk falling edge 주변에서 안정적으로 유지
    task send_ps2_bit;
        input bitval;
        begin
            kdata = bitval;
            // low phase
            #2000 kclk = 1'b0;
            // hold low long enough for debouncer/capture
            #2000 kclk = 1'b1;
            #2000;
        end
    endtask

    // 11비트 프레임 전송 (data는 LSB first)
    task send_ps2_byte;
        input [7:0] data;
        integer i;
        reg parity;
        begin
            parity = 1'b1; // odd parity 초기값 (데이터 비트에 따라 토글)
            // Start bit
            send_ps2_bit(1'b0);

            // Data bits LSB first
            for (i = 0; i < 8; i = i + 1) begin
                send_ps2_bit(data[i]);
                parity = parity ^ data[i];
            end

            // Parity bit (odd parity)
            send_ps2_bit(~parity); // 간단화된 계산(학습용)

            // Stop bit
            send_ps2_bit(1'b1);

            // inter-frame gap
            #5000;
        end
    endtask

    initial begin
        $display("=== tb_ps2receiver start ===");
        clk = 0;
        kclk = 1'b1;
        kdata = 1'b1;

        #5000;

        // Make code: 0x1C (예: 'A' 키의 대표적인 스캔코드)
        $display("Send make code 0x1C");
        send_ps2_byte(8'h1C);

        #20000;

        // Break code: 0xF0, 0x1C
        $display("Send break code 0xF0 0x1C");
        send_ps2_byte(8'hF0);
        send_ps2_byte(8'h1C);

        #20000;

        $display("keycode = %h, oflag = %b", keycode, oflag);
        $display("=== tb_ps2receiver done ===");
        $finish;
    end

    always @(posedge clk) begin
        if (oflag)
            $display("t=%0t oflag=1 keycode=%h (prev=%h curr=%h)", $time, keycode, keycode[15:8], keycode[7:0]);
    end
endmodule
