`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 06: Seven-Segment Basic
// - Displays a fixed pattern: "3210" on the 4 digits
// - Demonstrates:
//     1) Hex-to-7-segment decoding (active-low segments)
//     2) Digit multiplexing (active-low anodes)
//     3) Refresh counter for scanning digits
//
// Basys3 7-seg segment order: seg[6:0] = {g,f,e,d,c,b,a}
// Active-low: 0 = ON, 1 = OFF
// ============================================================
module sevenseg_basic #(
    parameter integer CLK_FREQ_HZ  = 100_000_000,
    parameter integer REFRESH_HZ   = 1000  // full display refresh rate
)(
    input  wire       clk,
    input  wire       btnU,      // reset
    output wire [6:0] seg,       // a,b,c,d,e,f,g (active-low)
    output wire       dp,        // decimal point (active-low)
    output wire [3:0] an         // anode enable (active-low)
);

    // --------------------------------------------------------
    // Refresh counter: generates digit select (0..3)
    // --------------------------------------------------------
    localparam integer REFRESH_COUNT = CLK_FREQ_HZ / (REFRESH_HZ * 4);
    localparam integer REF_CNT_WIDTH = $clog2(REFRESH_COUNT);

    reg [REF_CNT_WIDTH-1:0] refresh_cnt;
    reg [1:0]               digit_sel;

    always @(posedge clk) begin
        if (btnU) begin
            refresh_cnt <= 0;
            digit_sel   <= 2'd0;
        end else if (refresh_cnt == REFRESH_COUNT - 1) begin
            refresh_cnt <= 0;
            digit_sel   <= digit_sel + 1'b1;
        end else begin
            refresh_cnt <= refresh_cnt + 1'b1;
        end
    end

    // --------------------------------------------------------
    // Fixed values to display: AN3 AN2 AN1 AN0 -> 3 2 1 0
    // --------------------------------------------------------
    reg [3:0] hex_value;
    reg [3:0] an_reg;
    reg       dp_reg;

    always @(*) begin
        case (digit_sel)
            2'd0: begin
                an_reg    = 4'b1110; // enable AN0 (rightmost)
                hex_value = 4'h0;
                dp_reg    = 1'b1;    // dp off
            end
            2'd1: begin
                an_reg    = 4'b1101; // enable AN1
                hex_value = 4'h1;
                dp_reg    = 1'b1;
            end
            2'd2: begin
                an_reg    = 4'b1011; // enable AN2
                hex_value = 4'h2;
                dp_reg    = 1'b1;
            end
            default: begin
                an_reg    = 4'b0111; // enable AN3 (leftmost)
                hex_value = 4'h3;
                dp_reg    = 1'b0;    // dp on for demo
            end
        endcase
    end

    // --------------------------------------------------------
    // Hex to 7-seg decoder (active-low)
    // seg = {g,f,e,d,c,b,a}
    // --------------------------------------------------------
    function [6:0] hex_to_seg;
        input [3:0] h;
        begin
            case (h)
                4'h0: hex_to_seg = 7'b1000000;
                4'h1: hex_to_seg = 7'b1111001;
                4'h2: hex_to_seg = 7'b0100100;
                4'h3: hex_to_seg = 7'b0110000;
                4'h4: hex_to_seg = 7'b0011001;
                4'h5: hex_to_seg = 7'b0010010;
                4'h6: hex_to_seg = 7'b0000010;
                4'h7: hex_to_seg = 7'b1111000;
                4'h8: hex_to_seg = 7'b0000000;
                4'h9: hex_to_seg = 7'b0010000;
                4'hA: hex_to_seg = 7'b0001000;
                4'hB: hex_to_seg = 7'b0000011;
                4'hC: hex_to_seg = 7'b1000110;
                4'hD: hex_to_seg = 7'b0100001;
                4'hE: hex_to_seg = 7'b0000110;
                4'hF: hex_to_seg = 7'b0001110;
                default: hex_to_seg = 7'b1111111; // all off
            endcase
        end
    endfunction

    assign seg = hex_to_seg(hex_value);
    assign an  = an_reg;
    assign dp  = dp_reg;

endmodule

