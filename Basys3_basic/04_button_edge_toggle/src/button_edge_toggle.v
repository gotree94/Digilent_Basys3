`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 04: Button Edge Toggle
// - Detects a rising edge on BTNC and toggles LED0
// - Demonstrates:
//     1) 2-stage synchronizer for asynchronous button input
//     2) Debounce counter (stable-high time required)
//     3) Rising-edge detection (1 clock pulse)
//     4) Toggle register (sequential logic)
//
// BTNU is used as an active-high synchronous reset.
// ============================================================
module button_edge_toggle #(
    parameter integer CLK_FREQ_HZ    = 100_000_000, // Basys3 clock
    parameter integer DEBOUNCE_MS    = 20           // debounce time
)(
    input  wire       clk,        // 100 MHz clock
    input  wire       btnC,       // center button (toggle)
    input  wire       btnU,       // upper button (reset)
    output wire [15:0] led
);

    // --------------------------------------------------------
    // 1) Two-stage synchronizer (protects against metastability)
    // --------------------------------------------------------
    reg sync_0;
    reg sync_1;

    always @(posedge clk) begin
        sync_0 <= btnC;
        sync_1 <= sync_0;
    end

    // --------------------------------------------------------
    // 2) Debounce: accept new level only after it is stable
    // --------------------------------------------------------
    localparam integer DEBOUNCE_MAX = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam integer CNT_WIDTH    = $clog2(DEBOUNCE_MAX + 1);

    reg [CNT_WIDTH-1:0] debounce_cnt;
    reg                 btn_debounced;

    always @(posedge clk) begin
        if (btnU) begin
            debounce_cnt  <= 0;
            btn_debounced <= 1'b0;
        end else if (sync_1 == btn_debounced) begin
            // Input matches debounced state: reset counter
            debounce_cnt <= 0;
        end else begin
            // Input differs: count stable time
            if (debounce_cnt == DEBOUNCE_MAX - 1) begin
                btn_debounced <= sync_1;
                debounce_cnt  <= 0;
            end else begin
                debounce_cnt <= debounce_cnt + 1'b1;
            end
        end
    end

    // --------------------------------------------------------
    // 3) Rising-edge detection (one-cycle pulse)
    // --------------------------------------------------------
    reg btn_debounced_d;

    always @(posedge clk) begin
        if (btnU)
            btn_debounced_d <= 1'b0;
        else
            btn_debounced_d <= btn_debounced;
    end

    wire btn_rise = btn_debounced & ~btn_debounced_d;

    // --------------------------------------------------------
    // 4) Toggle LED0 on each rising edge
    // --------------------------------------------------------
    reg led0_toggle;

    always @(posedge clk) begin
        if (btnU)
            led0_toggle <= 1'b0;
        else if (btn_rise)
            led0_toggle <= ~led0_toggle;
    end

    // Show useful signals on LEDs for learning/debugging
    assign led[0]  = led0_toggle;   // toggled output
    assign led[1]  = btnC;          // raw button input
    assign led[2]  = sync_1;        // synchronized input
    assign led[3]  = btn_debounced; // debounced level
    assign led[4]  = btn_rise;      // 1-cycle pulse (may be too fast to see)
    assign led[15:5] = 11'b0;

endmodule
