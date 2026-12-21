`timescale 1ns / 1ps
// 간단한 Abacus Top 시뮬레이션 TB (학습용)
// - 100MHz 클럭 생성
// - 스위치로 A/B 입력 후 각 연산 버튼을 눌러 파형 확인
// 주의: 원본 프로젝트에는 별도 TB가 없으며, 이 TB는 동작 관찰용입니다.

module tb_basys3_abacus_top;
    reg clk;
    reg btnC, btnU, btnD, btnR, btnL;
    reg [15:0] sw;
    wire [15:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;

    Basys3_Abacus_Top dut (
        .clk(clk),
        .btnC(btnC),
        .btnU(btnU),
        .btnD(btnD),
        .btnR(btnR),
        .btnL(btnL),
        .sw(sw),
        .led(led),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // 100MHz clock
    always #5 clk = ~clk;

    initial begin
        clk = 0;
        btnC = 0; btnU = 0; btnD = 0; btnR = 0; btnL = 0;
        sw = 16'h0000;

        // reset/clear pulse
        #100 btnC = 1; #100 btnC = 0;

        // A=9 (SW15:8), B=4 (SW7:0) => sum=13, diff=5, product=36, quotient=2, remainder=1
        sw[15:8] = 8'd9;
        sw[7:0]  = 8'd4;
        #2000;

        // Addition mode (default: no op button pressed)
        #5000;

        // Subtraction (btnU)
        btnU = 1; #5000; btnU = 0; #2000;

        // Multiplication (btnD)
        btnD = 1; #5000; btnD = 0; #2000;

        // Division quotient (btnR)
        btnR = 1; #5000; btnR = 0; #2000;

        // Division remainder (btnL)
        btnL = 1; #5000; btnL = 0; #2000;

        $display("Simulation finished. Inspect seg/an/led waves.");
        $finish;
    end
endmodule
