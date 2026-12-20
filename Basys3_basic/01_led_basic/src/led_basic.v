`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 01: LED Basic Output
// - Demonstrates simple combinational output to LEDs
// - Some LEDs are driven by constants, others by a small pattern
// ============================================================
module led_basic (
    output wire [15:0] led   // LD15..LD0
);

    // Turn on LD0, LD2, LD4, LD6 with a fixed pattern (0b0101_0101 on lower byte)
    // Turn on LD15 and LD8 to show upper-bit control
    assign led[7:0]   = 8'b0101_0101;
    assign led[15:8]  = 8'b1000_0001;

endmodule
