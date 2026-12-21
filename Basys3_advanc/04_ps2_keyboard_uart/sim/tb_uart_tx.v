`timescale 1ns / 1ps
// UART TX 단독 테스트벤치 (학습용)
// - 100MHz clk
// - start 펄스와 함께 1바이트 전송
// - tx 파형을 통해 Start/Data/Stop 비트 확인

module tb_uart_tx;
    reg clk;
    reg [7:0] tbus;
    reg start;
    wire tx;
    wire ready;

    // 기본 파라미터(9600bps, 100MHz) 사용
    uart_tx dut (
        .clk(clk),
        .tbus(tbus),
        .start(start),
        .tx(tx),
        .ready(ready)
    );

    always #5 clk = ~clk; // 100MHz

    initial begin
        $display("=== tb_uart_tx start ===");
        clk = 0;
        tbus = 8'h41; // 'A'
        start = 0;

        // 초기 안정화
        #100;

        // 1바이트 전송 시작 (start는 1클럭 펄스)
        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        // 전송 완료 대기 (9600bps 기준 1바이트 약 1.04ms)
        wait(ready == 1'b1);
        #1000;

        // 두 번째 바이트 전송
        tbus = 8'h55; // 'U'
        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        wait(ready == 1'b1);
        #1000;

        $display("=== tb_uart_tx done ===");
        $finish;
    end

    // 파형 관찰용 모니터 (시뮬레이터 콘솔이 길어질 수 있음)
    // always @(negedge tx) $display("t=%0t tx fell (start bit?)", $time);
endmodule
