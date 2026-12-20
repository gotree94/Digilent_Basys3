`timescale 1ns / 1ps
// Testbench for Example 04: Button Edge Toggle
// Uses small debounce parameters to keep simulation fast.

module tb_button_edge_toggle;

    reg clk;
    reg btnC;
    reg btnU;
    wire [15:0] led;

    // Use small parameters for simulation:
    // 1 kHz clock, 2 ms debounce -> 2 cycles debounce window
    button_edge_toggle #(
        .CLK_FREQ_HZ(1000),
        .DEBOUNCE_MS(2)
    ) uut (
        .clk(clk),
        .btnC(btnC),
        .btnU(btnU),
        .led(led)
    );

    // 1 kHz clock -> 1 ms period
    always #0.5 clk = ~clk;

    task press_button;
        begin
            // Simulate a noisy press then stable press
            btnC = 1; #1;
            btnC = 0; #1;
            btnC = 1; #1;
            btnC = 1; #5; // stable long enough for debounce
        end
    endtask

    task release_button;
        begin
            btnC = 0; #1;
            btnC = 1; #1;
            btnC = 0; #5; // stable release
        end
    endtask

    initial begin
        $display("=== TB: button_edge_toggle ===");
        clk = 0;
        btnC = 0;
        btnU = 1;

        // Hold reset for a few cycles
        #5;
        btnU = 0;
        #5;

        $display("Initial LED0 = %b", led[0]);

        // First press -> toggle on
        press_button();
        #2;
        $display("After 1st press, LED0 = %b", led[0]);
        release_button();
        #2;

        // Second press -> toggle off
        press_button();
        #2;
        $display("After 2nd press, LED0 = %b", led[0]);
        release_button();
        #2;

        // Third press -> toggle on
        press_button();
        #2;
        $display("After 3rd press, LED0 = %b", led[0]);
        release_button();
        #2;

        if (led[0] === 1'b1)
            $display("PASS: LED toggled as expected (ended ON).");
        else
            $display("FAIL: Unexpected LED state.");

        #10;
        $finish;
    end

endmodule
