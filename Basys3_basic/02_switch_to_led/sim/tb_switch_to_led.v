`timescale 1ns / 1ps
// Testbench for Example 02: Switch to LED

module tb_switch_to_led;

    reg  [15:0] sw;
    wire [15:0] led;

    switch_to_led uut (
        .sw(sw),
        .led(led)
    );

    integer i;
    reg [15:0] test_val;

    initial begin
        $display("=== TB: switch_to_led ===");
        sw = 16'h0000;
        #10;

        // Test a few patterns
        for (i = 0; i < 8; i = i + 1) begin
            case (i)
                0: test_val = 16'h0000;
                1: test_val = 16'hFFFF;
                2: test_val = 16'hAAAA;
                3: test_val = 16'h5555;
                4: test_val = 16'h00FF;
                5: test_val = 16'hFF00;
                6: test_val = 16'h1234;
                default: test_val = 16'h8001;
            endcase

            sw = test_val;
            #10;
            $display("sw=%h led=%h", sw, led);
            if (led !== sw) begin
                $display("FAIL: mismatch at i=%0d", i);
                $finish;
            end
        end

        $display("PASS: led follows sw for all test patterns.");
        $finish;
    end

endmodule
