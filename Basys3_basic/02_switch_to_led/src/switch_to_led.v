`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 02: Switch to LED
// - Directly connects 16 slide switches to 16 LEDs
// - Demonstrates input/output ports and continuous assignment
// ============================================================
module switch_to_led (
    input  wire [15:0] sw,   // SW15..SW0
    output wire [15:0] led   // LD15..LD0
);

    // Combinational assignment: output follows input immediately
    assign led = sw;

endmodule
