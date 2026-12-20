`timescale 1ns / 1ps
// Testbench for Example 05: Clock Blink
// Uses small parameters for fast simulation.

module tb_clock_blink;

    reg clk;
    reg btnU;
    wire [15:0] led;

    // 100 Hz clock, 5 Hz blink -> half period = 10 cycles
    clock_blink #(
        .CLK_FREQ_HZ(100),
        .BLINK_HZ(5)
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .led(led)
    );

    // 100 Hz clock -> 10 ms period in real time, but we use 10ns here as "1 cycle"
    always #5 clk = ~clk;

    initial begin
        $display("=== TB: clock_blink ===");
        clk = 0;
        btnU = 1;
        #20;
        btnU = 0;

        // Observe a few toggles
        repeat (80) @(posedge clk);

        $display("Time=%0t blink=%b counter_low=%0d", $time, led[0], led[7:1]);
        $display("Simulation finished (check waveform for blinking).");
        $finish;
    end

endmodule
