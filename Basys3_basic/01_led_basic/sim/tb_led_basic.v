`timescale 1ns / 1ps
// Testbench for Example 01: LED Basic Output
// Pure combinational module, so we just check the constant outputs.

module tb_led_basic;

    wire [15:0] led;

    // Instantiate the Unit Under Test (UUT)
    led_basic uut (
        .led(led)
    );

    initial begin
        $display("=== TB: led_basic ===");
        #10; // wait a little for signals to settle

        $display("led = %b (hex %h)", led, led);

        if (led === 16'b1000_0001_0101_0101)
            $display("PASS: LED pattern matches expected value.");
        else
            $display("FAIL: Expected 1000000101010101, got %b", led);

        #10;
        $finish;
    end

endmodule
