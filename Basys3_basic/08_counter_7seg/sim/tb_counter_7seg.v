`timescale 1ns / 1ps
// Testbench for Example 08: Counter + 7-Segment
// Uses small parameters for fast simulation.

module tb_counter_7seg;

    reg clk;
    reg btnU;
    reg btnC;
    reg [15:0] sw;
    wire [6:0] seg;
    wire dp;
    wire [3:0] an;
    wire [15:0] led;

    // Small params:
    // CLK=1kHz, refresh=200Hz, slow=10Hz, fast=50Hz, debounce=2ms
    counter_7seg #(
        .CLK_FREQ_HZ(1000),
        .REFRESH_HZ(200),
        .SLOW_HZ(10),
        .FAST_HZ(50),
        .DEBOUNCE_MS(2)
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .btnC(btnC),
        .sw(sw),
        .seg(seg),
        .dp(dp),
        .an(an),
        .led(led)
    );

    always #0.5 clk = ~clk; // 1kHz

    task press_btnC;
        begin
            btnC = 1; #6;  // long enough for debounce
            btnC = 0; #6;
        end
    endtask

    initial begin
        $display("=== TB: counter_7seg ===");
        clk = 0;
        btnU = 1;
        btnC = 0;
        sw = 16'h0000;
        #10;
        btnU = 0;

        // Manual step while paused (SW0=0)
        $display("Manual step test (paused)...");
        press_btnC();
        press_btnC();
        #5;
        $display("Count after 2 manual steps = %h", led);

        // Auto count at slow speed (SW0=1, SW1=0)
        $display("Auto count slow...");
        sw[0] = 1; sw[1] = 0;
        #500; // enough ticks for several increments
        $display("Count after slow run = %h", led);

        // Auto count at fast speed (SW1=1)
        $display("Auto count fast...");
        sw[1] = 1;
        #300;
        $display("Count after fast run = %h", led);

        // Pause
        sw[0] = 0;
        #100;
        $display("Final count (paused) = %h", led);

        $finish;
    end

endmodule
