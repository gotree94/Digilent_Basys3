`timescale 1ns / 1ps
// Testbench for Example 03: Switch Logic

module tb_switch_logic;

    reg  [15:0] sw;
    wire [15:0] led;

    switch_logic uut (
        .sw(sw),
        .led(led)
    );

    task check;
        input [15:0] sw_in;
        input [15:0] expected;
        begin
            sw = sw_in;
            #10;
            if (led !== expected) begin
                $display("FAIL: sw=%h expected=%h got=%h", sw_in, expected, led);
                $finish;
            end else begin
                $display("PASS: sw=%h led=%h", sw_in, led);
            end
        end
    endtask

    reg [15:0] exp;

    initial begin
        $display("=== TB: switch_logic ===");
        sw = 0;
        #10;

        // Case 1: all zeros
        exp = 16'h0000;
        exp[0] = 1'b0 & 1'b0;
        exp[1] = 1'b0 | 1'b0;
        exp[2] = 1'b0 ^ 1'b0;
        exp[3] = ~1'b0;          // becomes 1
        check(16'h0000, exp);

        // Case 2: SW0=1, SW1=0
        exp = 16'h0000;
        exp[0] = 1'b1 & 1'b0;
        exp[1] = 1'b1 | 1'b0;
        exp[2] = 1'b1 ^ 1'b0;
        exp[3] = ~1'b1;
        check(16'h0001, exp);

        // Case 3: SW0=1, SW1=1
        exp = 16'h0000;
        exp[0] = 1'b1 & 1'b1;
        exp[1] = 1'b1 | 1'b1;
        exp[2] = 1'b1 ^ 1'b1;
        exp[3] = ~1'b1;
        check(16'h0003, exp);

        // Case 4: bitwise test
        // SW7:4 = 4'b1010 (0xA), SW11:8 = 4'b1100 (0xC)
        sw = 16'h0000;
        sw[7:4]  = 4'b1010;
        sw[11:8] = 4'b1100;
        exp = 16'h0000;
        exp[0] = sw[0] & sw[1];
        exp[1] = sw[0] | sw[1];
        exp[2] = sw[0] ^ sw[1];
        exp[3] = ~sw[0];
        exp[7:4]   = 4'b1010 & 4'b1100; // 1000
        exp[11:8]  = 4'b1010 | 4'b1100; // 1110
        exp[15:12] = 4'b1010 ^ 4'b1100; // 0110
        check(sw, exp);

        $display("All tests passed.");
        $finish;
    end

endmodule
