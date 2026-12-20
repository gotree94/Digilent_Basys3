`timescale 1ns / 1ps
// Testbench for Example 07: Seven-Segment HEX Display

module tb_sevenseg_hex;

    reg clk;
    reg btnU;
    reg [15:0] sw;
    wire [6:0] seg;
    wire dp;
    wire [3:0] an;

    sevenseg_hex #(
        .CLK_FREQ_HZ(1000),
        .REFRESH_HZ(200)
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .sw(sw),
        .seg(seg),
        .dp(dp),
        .an(an)
    );

    always #5 clk = ~clk;

    initial begin
        $display("=== TB: sevenseg_hex ===");
        clk = 0;
        btnU = 1;
        sw = 16'h0000;
        #20;
        btnU = 0;

        // Show AB12 on the display
        sw = 16'hAB12;
        repeat (20) begin
            @(posedge clk);
            $display("t=%0t sw=%h an=%b seg=%b", $time, sw, an, seg);
        end

        // Change to 5E6F
        sw = 16'h5E6F;
        repeat (20) begin
            @(posedge clk);
            $display("t=%0t sw=%h an=%b seg=%b", $time, sw, an, seg);
        end

        $display("Simulation finished. Verify seg/an changes with sw.");
        $finish;
    end

endmodule
