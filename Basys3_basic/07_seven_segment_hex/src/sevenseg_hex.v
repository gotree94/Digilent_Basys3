`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 07: Seven-Segment HEX Display
// - Displays the 16-bit switch value as 4-digit hexadecimal
// - Demonstrates:
//     1) Reading switch inputs
//     2) 7-segment multiplexing/scanning
//     3) Hex-to-7-segment decoding
//
// Digit mapping:
//   AN3 (leftmost)  <- SW[15:12]
//   AN2             <- SW[11:8]
//   AN1             <- SW[7:4]
//   AN0 (rightmost) <- SW[3:0]
// ============================================================
module sevenseg_hex #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer REFRESH_HZ  = 1000
)(
    input  wire        clk,
    input  wire        btnU,      // reset
    input  wire [15:0] sw,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an
);

    // --------------------------------------------------------
    // Refresh counter for digit scanning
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
    // Select nibble and anode based on active digit
    // --------------------------------------------------------
    reg [3:0] hex_value;
    reg [3:0] an_reg;

    always @(*) begin
        case (digit_sel)
            2'd0: begin
                an_reg    = 4'b1110; // AN0
                hex_value = sw[3:0];
            end
            2'd1: begin
                an_reg    = 4'b1101; // AN1
                hex_value = sw[7:4];
            end
            2'd2: begin
                an_reg    = 4'b1011; // AN2
                hex_value = sw[11:8];
            end
            default: begin
                an_reg    = 4'b0111; // AN3
                hex_value = sw[15:12];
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
                default: hex_to_seg = 7'b1111111;
            endcase
        end
    endfunction

    assign seg = hex_to_seg(hex_value);
    assign an  = an_reg;
    assign dp  = 1'b1; // decimal point off

endmodule

