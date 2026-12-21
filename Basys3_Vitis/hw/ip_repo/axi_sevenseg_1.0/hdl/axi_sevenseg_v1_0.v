`timescale 1ns / 1ps
// ============================================================
// AXI4-Lite 7-Segment Controller for Basys3 (custom IP top)
// - Reuses seven_segment_decoder.v (from Basys3_advanc)
// - MicroBlaze/firmware writes digit values via AXI registers
// - Hardware performs multiplexed scanning (active-low anode)
//
// Register map (byte offsets):
//   0x00 (slv_reg0): digits
//         [3:0]   = digit0 (rightmost, AN0)
//         [7:4]   = digit1 (AN1)
//         [11:8]  = digit2 (AN2)
//         [15:12] = digit3 (leftmost, AN3)
//   0x04 (slv_reg1): control
//         [3:0]   = dp mask (active-low, 0 = decimal point ON)
//         [4]     = display enable (1=on, 0=all off)
//         [31:5]  = reserved
//   0x08 (slv_reg2): status (read-only)
//         [15:0]  = refresh counter snapshot
//   0x0C (slv_reg3): reserved
// ============================================================
module axi_sevenseg_v1_0 #(
    parameter integer C_S00_AXI_DATA_WIDTH = 32,
    parameter integer C_S00_AXI_ADDR_WIDTH = 4,
    parameter integer REFRESH_COUNT        = 20000 // 100MHz / (20000*4) ~= 1.25kHz/digit
)(
    // 7-segment output pins (to Basys3)
    output wire [6:0] seg,
    output wire       dp,
    output wire [3:0] an,

    // AXI4-Lite slave interface
    input  wire  s00_axi_aclk,
    input  wire  s00_axi_aresetn,
    input  wire [C_S00_AXI_ADDR_WIDTH-1 : 0] s00_axi_awaddr,
    input  wire [2 : 0] s00_axi_awprot,
    input  wire  s00_axi_awvalid,
    output wire  s00_axi_awready,
    input  wire [C_S00_AXI_DATA_WIDTH-1 : 0] s00_axi_wdata,
    input  wire [(C_S00_AXI_DATA_WIDTH/8)-1 : 0] s00_axi_wstrb,
    input  wire  s00_axi_wvalid,
    output wire  s00_axi_wready,
    output wire [1 : 0] s00_axi_bresp,
    output wire  s00_axi_bvalid,
    input  wire  s00_axi_bready,
    input  wire [C_S00_AXI_ADDR_WIDTH-1 : 0] s00_axi_araddr,
    input  wire [2 : 0] s00_axi_arprot,
    input  wire  s00_axi_arvalid,
    output wire  s00_axi_arready,
    output wire [C_S00_AXI_DATA_WIDTH-1 : 0] s00_axi_rdata,
    output wire [1 : 0] s00_axi_rresp,
    output wire  s00_axi_rvalid,
    input  wire  s00_axi_rready
);

    // Wires from AXI register block to display logic
    wire [15:0] digits_flat;
    wire [3:0]  dp_mask;
    wire        display_en;
    wire [15:0] refresh_snapshot;

    axi_sevenseg_v1_0_S00_AXI #(
        .C_S_AXI_DATA_WIDTH(C_S00_AXI_DATA_WIDTH),
        .C_S_AXI_ADDR_WIDTH(C_S00_AXI_ADDR_WIDTH)
    ) axi_sevenseg_v1_0_S00_AXI_inst (
        .digits_flat(digits_flat),
        .dp_mask(dp_mask),
        .display_en(display_en),
        .refresh_snapshot(refresh_snapshot),
        .S_AXI_ACLK(s00_axi_aclk),
        .S_AXI_ARESETN(s00_axi_aresetn),
        .S_AXI_AWADDR(s00_axi_awaddr),
        .S_AXI_AWPROT(s00_axi_awprot),
        .S_AXI_AWVALID(s00_axi_awvalid),
        .S_AXI_AWREADY(s00_axi_awready),
        .S_AXI_WDATA(s00_axi_wdata),
        .S_AXI_WSTRB(s00_axi_wstrb),
        .S_AXI_WVALID(s00_axi_wvalid),
        .S_AXI_WREADY(s00_axi_wready),
        .S_AXI_BRESP(s00_axi_bresp),
        .S_AXI_BVALID(s00_axi_bvalid),
        .S_AXI_BREADY(s00_axi_bready),
        .S_AXI_ARADDR(s00_axi_araddr),
        .S_AXI_ARPROT(s00_axi_arprot),
        .S_AXI_ARVALID(s00_axi_arvalid),
        .S_AXI_ARREADY(s00_axi_arready),
        .S_AXI_RDATA(s00_axi_rdata),
        .S_AXI_RRESP(s00_axi_rresp),
        .S_AXI_RVALID(s00_axi_rvalid),
        .S_AXI_RREADY(s00_axi_rready)
    );

    // --------------------------------------------------------
    // Display scan logic (hardware)
    // --------------------------------------------------------
    localparam integer CNT_WIDTH = (REFRESH_COUNT <= 2) ? 1 : $clog2(REFRESH_COUNT);

    reg [CNT_WIDTH-1:0] refresh_cnt;
    reg [1:0]           digit_sel;

    always @(posedge s00_axi_aclk) begin
        if (!s00_axi_aresetn) begin
            refresh_cnt <= 0;
            digit_sel   <= 2'd0;
        end else if (refresh_cnt == REFRESH_COUNT - 1) begin
            refresh_cnt <= 0;
            digit_sel   <= digit_sel + 1'b1;
        end else begin
            refresh_cnt <= refresh_cnt + 1'b1;
        end
    end

    assign refresh_snapshot = {{(16-CNT_WIDTH){1'b0}}, refresh_cnt};

    reg [3:0] active_digit;
    reg [3:0] an_reg;
    reg       dp_reg;

    always @(*) begin
        case (digit_sel)
            2'd0: begin
                an_reg       = 4'b1110; // AN0
                active_digit = digits_flat[3:0];
                dp_reg       = dp_mask[0];
            end
            2'd1: begin
                an_reg       = 4'b1101; // AN1
                active_digit = digits_flat[7:4];
                dp_reg       = dp_mask[1];
            end
            2'd2: begin
                an_reg       = 4'b1011; // AN2
                active_digit = digits_flat[11:8];
                dp_reg       = dp_mask[2];
            end
            default: begin
                an_reg       = 4'b0111; // AN3
                active_digit = digits_flat[15:12];
                dp_reg       = dp_mask[3];
            end
        endcase
    end

    wire [6:0] seg_decoded;

    // Reuse decoder module from Basys3_advanc project
    seven_segment_decoder u_decoder (
        .digit(active_digit),
        .seven_seg_cat(seg_decoded)
    );

    assign seg = (display_en) ? seg_decoded : 7'b1111111;
    assign an  = (display_en) ? an_reg      : 4'b1111;
    assign dp  = (display_en) ? dp_reg      : 1'b1;

endmodule
