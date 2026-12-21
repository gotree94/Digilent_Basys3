`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 03: Switch Logic
// - Demonstrates combinational logic operations
// - Uses switches as inputs and LEDs as outputs
//
// Mapping:
//   LED0 = SW0 AND SW1
//   LED1 = SW0 OR  SW1
//   LED2 = SW0 XOR SW1
//   LED3 = NOT SW0
//   LED7:4   = SW7:4  AND SW11:8  (bitwise)
//   LED11:8  = SW7:4  OR  SW11:8  (bitwise)
//   LED15:12 = SW7:4  XOR SW11:8  (bitwise)
// ============================================================
module switch_logic (
    input  wire [15:0] sw,
    output wire [15:0] led
);

    // --- Single-bit logic examples (use SW0, SW1) ---
    assign led[0] = sw[0] & sw[1];   // AND
    assign led[1] = sw[0] | sw[1];   // OR
    assign led[2] = sw[0] ^ sw[1];   // XOR
    assign led[3] = ~sw[0];          // NOT

    // --- Bitwise logic examples (use SW7:4 and SW11:8) ---
    assign led[7:4]   = sw[7:4] & sw[11:8];   // Bitwise AND
    assign led[11:8]  = sw[7:4] | sw[11:8];   // Bitwise OR
    assign led[15:12] = sw[7:4] ^ sw[11:8];   // Bitwise XOR

endmodule
