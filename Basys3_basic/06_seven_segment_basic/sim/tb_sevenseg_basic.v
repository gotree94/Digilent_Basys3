`timescale 1ns / 1ps
// Testbench for Example 06: Seven-Segment Basic

module tb_sevenseg_basic;

    reg clk;
    reg btnU;
    wire [6:0] seg;
    wire dp;
    wire [3:0] an;

    // Small refresh count for simulation
    sevenseg_basic #(
        .CLK_FREQ_HZ(1000),
        .REFRESH_HZ(200)   // refresh_count = 1000/(200*4) = 1 (fast scan for sim)
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .seg(seg),
        .dp(dp),
        .an(an)
    );

    always #5 clk = ~clk; // 100 kHz-like in this timebase

    initial begin
        $display("=== TB: sevenseg_basic ===");
        clk = 0;
        btnU = 1;
        #20;
        btnU = 0;

        // Run long enough to see all 4 digits scanned several times
        repeat (40) begin
            @(posedge clk);
            $display("t=%0t an=%b seg=%b dp=%b", $time, an, seg, dp);
        end

        $display("Simulation finished. Check waveform for digit scanning.");
        $finish;
    end

endmodule
