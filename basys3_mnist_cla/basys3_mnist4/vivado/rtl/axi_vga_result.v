// axi_vga_result.v - Basys3용 소형 AXI4-Lite VGA 결과 표시 IP
//
// 목적: MNIST 예측 숫자(0~9)를 VGA(640x480@60) 화면 중앙에 크게 표시
// 설계: 프레임버퍼 없이 7-segment 스타일 도형을 조합 논리로 그림 (BRAM 없음)
//
// AXI-Lite 레지스터 (offset)
//   0x00 CTRL     [0]=enable(1=표시), [1]=color_invert
//   0x04 DIGIT    [3:0]=표시할 숫자(0~9), 그 외=blank
//   0x08 FG_COLOR [11:0]=RGB444 전경색 (기본 0x0F0=green)
//   0x0C BG_COLOR [11:0]=RGB444 배경색 (기본 0x000=black)
//
// 클럭: aclk = 100MHz (내부에서 25MHz pixel enable 생성)
// 리셋: aresetn (active-low)

`timescale 1ns / 1ps

module axi_vga_result #(
    parameter integer C_S_AXI_ADDR_WIDTH = 4,
    parameter integer C_S_AXI_DATA_WIDTH = 32
)(
    input  wire                          aclk,
    input  wire                          aresetn,

    // AXI4-Lite slave
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_awaddr,
    input  wire                          s_axi_awvalid,
    output wire                          s_axi_awready,
    input  wire [C_S_AXI_DATA_WIDTH-1:0] s_axi_wdata,
    input  wire [3:0]                    s_axi_wstrb,
    input  wire                          s_axi_wvalid,
    output wire                          s_axi_wready,
    output wire [1:0]                    s_axi_bresp,
    output wire                          s_axi_bvalid,
    input  wire                          s_axi_bready,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_araddr,
    input  wire                          s_axi_arvalid,
    output wire                          s_axi_arready,
    output wire [C_S_AXI_DATA_WIDTH-1:0] s_axi_rdata,
    output wire [1:0]                    s_axi_rresp,
    output wire                          s_axi_rvalid,
    input  wire                          s_axi_rready,

    // VGA outputs (Basys3 RGB444)
    output wire                          hsync,
    output wire                          vsync,
    output wire [3:0]                    vga_r,
    output wire [3:0]                    vga_g,
    output wire [3:0]                    vga_b
);

    // ---------------------------------------------------------------------
    // AXI4-Lite minimal slave
    // ---------------------------------------------------------------------
    reg awready_r;
    reg wready_r;
    reg bvalid_r;
    reg arready_r;
    reg [C_S_AXI_DATA_WIDTH-1:0] rdata_r;
    reg rvalid_r;
    reg [C_S_AXI_ADDR_WIDTH-1:0] awaddr_r;

    reg [C_S_AXI_DATA_WIDTH-1:0] reg_ctrl;     // 0x0
    reg [C_S_AXI_DATA_WIDTH-1:0] reg_digit;    // 0x4
    reg [C_S_AXI_DATA_WIDTH-1:0] reg_fg;       // 0x8
    reg [C_S_AXI_DATA_WIDTH-1:0] reg_bg;       // 0xC

    assign s_axi_awready = awready_r;
    assign s_axi_wready  = wready_r;
    assign s_axi_bresp   = 2'b00;
    assign s_axi_bvalid  = bvalid_r;
    assign s_axi_arready = arready_r;
    assign s_axi_rdata   = rdata_r;
    assign s_axi_rresp   = 2'b00;
    assign s_axi_rvalid  = rvalid_r;

    // write address handshake
    always @(posedge aclk) begin
        if (!aresetn) begin
            awready_r <= 1'b0;
            awaddr_r  <= {C_S_AXI_ADDR_WIDTH{1'b0}};
        end else begin
            if (!awready_r && s_axi_awvalid && s_axi_wvalid && !bvalid_r) begin
                awready_r <= 1'b1;
                awaddr_r  <= s_axi_awaddr;
            end else begin
                awready_r <= 1'b0;
            end
        end
    end

    // write data handshake
    always @(posedge aclk) begin
        if (!aresetn) begin
            wready_r <= 1'b0;
        end else begin
            if (!wready_r && s_axi_wvalid && s_axi_awvalid && !bvalid_r)
                wready_r <= 1'b1;
            else
                wready_r <= 1'b0;
        end
    end

    // write registers
    wire do_write = awready_r && s_axi_awvalid && wready_r && s_axi_wvalid;
    always @(posedge aclk) begin
        if (!aresetn) begin
            reg_ctrl  <= 32'h0000_0001; // enable=1
            reg_digit <= 32'h0000_000F; // blank
            reg_fg    <= 32'h0000_00F0; // green (RGB444: R=0,G=F,B=0 => 0x0F0)
            reg_bg    <= 32'h0000_0000; // black
        end else if (do_write) begin
            case (awaddr_r[3:2])
                2'b00: begin
                    if (s_axi_wstrb[0]) reg_ctrl[7:0]   <= s_axi_wdata[7:0];
                    if (s_axi_wstrb[1]) reg_ctrl[15:8]  <= s_axi_wdata[15:8];
                    if (s_axi_wstrb[2]) reg_ctrl[23:16] <= s_axi_wdata[23:16];
                    if (s_axi_wstrb[3]) reg_ctrl[31:24] <= s_axi_wdata[31:24];
                end
                2'b01: begin
                    if (s_axi_wstrb[0]) reg_digit[7:0]   <= s_axi_wdata[7:0];
                    if (s_axi_wstrb[1]) reg_digit[15:8]  <= s_axi_wdata[15:8];
                    if (s_axi_wstrb[2]) reg_digit[23:16] <= s_axi_wdata[23:16];
                    if (s_axi_wstrb[3]) reg_digit[31:24] <= s_axi_wdata[31:24];
                end
                2'b10: begin
                    if (s_axi_wstrb[0]) reg_fg[7:0]   <= s_axi_wdata[7:0];
                    if (s_axi_wstrb[1]) reg_fg[15:8]  <= s_axi_wdata[15:8];
                    if (s_axi_wstrb[2]) reg_fg[23:16] <= s_axi_wdata[23:16];
                    if (s_axi_wstrb[3]) reg_fg[31:24] <= s_axi_wdata[31:24];
                end
                2'b11: begin
                    if (s_axi_wstrb[0]) reg_bg[7:0]   <= s_axi_wdata[7:0];
                    if (s_axi_wstrb[1]) reg_bg[15:8]  <= s_axi_wdata[15:8];
                    if (s_axi_wstrb[2]) reg_bg[23:16] <= s_axi_wdata[23:16];
                    if (s_axi_wstrb[3]) reg_bg[31:24] <= s_axi_wdata[31:24];
                end
            endcase
        end
    end

    // write response
    always @(posedge aclk) begin
        if (!aresetn) begin
            bvalid_r <= 1'b0;
        end else begin
            if (do_write && !bvalid_r)
                bvalid_r <= 1'b1;
            else if (bvalid_r && s_axi_bready)
                bvalid_r <= 1'b0;
        end
    end

    // read address handshake
    always @(posedge aclk) begin
        if (!aresetn) begin
            arready_r <= 1'b0;
        end else begin
            if (!arready_r && s_axi_arvalid && !rvalid_r)
                arready_r <= 1'b1;
            else
                arready_r <= 1'b0;
        end
    end

    // read data
    always @(posedge aclk) begin
        if (!aresetn) begin
            rvalid_r <= 1'b0;
            rdata_r  <= {C_S_AXI_DATA_WIDTH{1'b0}};
        end else begin
            if (arready_r && s_axi_arvalid && !rvalid_r) begin
                rvalid_r <= 1'b1;
                case (s_axi_araddr[3:2])
                    2'b00: rdata_r <= reg_ctrl;
                    2'b01: rdata_r <= reg_digit;
                    2'b10: rdata_r <= reg_fg;
                    2'b11: rdata_r <= reg_bg;
                    default: rdata_r <= 32'h0;
                endcase
            end else if (rvalid_r && s_axi_rready) begin
                rvalid_r <= 1'b0;
            end
        end
    end

    // ---------------------------------------------------------------------
    // VGA timing (640x480@60Hz), 100MHz -> 25MHz pixel enable
    // ---------------------------------------------------------------------
    reg [1:0] pix_div;
    reg       pix_en;
    reg [9:0] hcount;
    reg [9:0] vcount;

    localparam H_VISIBLE = 640;
    localparam H_FP      = 16;
    localparam H_SYNC    = 96;
    localparam H_BP      = 48;
    localparam H_TOTAL   = 800;

    localparam V_VISIBLE = 480;
    localparam V_FP      = 10;
    localparam V_SYNC    = 2;
    localparam V_BP      = 33;
    localparam V_TOTAL   = 525;

    always @(posedge aclk) begin
        if (!aresetn) begin
            pix_div <= 2'd0;
            pix_en  <= 1'b0;
        end else begin
            pix_div <= pix_div + 2'd1;
            pix_en  <= (pix_div == 2'd3);
        end
    end

    always @(posedge aclk) begin
        if (!aresetn) begin
            hcount <= 10'd0;
            vcount <= 10'd0;
        end else if (pix_en) begin
            if (hcount == H_TOTAL - 1) begin
                hcount <= 10'd0;
                if (vcount == V_TOTAL - 1)
                    vcount <= 10'd0;
                else
                    vcount <= vcount + 10'd1;
            end else begin
                hcount <= hcount + 10'd1;
            end
        end
    end

    wire active = (hcount < H_VISIBLE) && (vcount < V_VISIBLE);
    reg hsync_r;
    reg vsync_r;
    always @(posedge aclk) begin
        if (!aresetn) begin
            hsync_r <= 1'b1;
            vsync_r <= 1'b1;
        end else if (pix_en) begin
            hsync_r <= ~((hcount >= H_VISIBLE + H_FP) && (hcount < H_VISIBLE + H_FP + H_SYNC));
            vsync_r <= ~((vcount >= V_VISIBLE + V_FP) && (vcount < V_VISIBLE + V_FP + V_SYNC));
        end
    end
    assign hsync = hsync_r;
    assign vsync = vsync_r;

    // ---------------------------------------------------------------------
    // Digit rendering (7-segment style, no framebuffer/ROM)
    // ---------------------------------------------------------------------
    wire [3:0] digit = reg_digit[3:0];
    wire       en    = reg_ctrl[0];
    wire       inv   = reg_ctrl[1];

    // 7-segment on/off per digit: bit6=A(top),5=B,4=C,3=D,2=E,1=F,0=G(mid)
    reg [6:0] seg_on;
    always @(*) begin
        case (digit)
            4'd0: seg_on = 7'b1111110;
            4'd1: seg_on = 7'b0110000;
            4'd2: seg_on = 7'b1101101;
            4'd3: seg_on = 7'b1111001;
            4'd4: seg_on = 7'b0110011;
            4'd5: seg_on = 7'b1011011;
            4'd6: seg_on = 7'b1011111;
            4'd7: seg_on = 7'b1110000;
            4'd8: seg_on = 7'b1111111;
            4'd9: seg_on = 7'b1111011;
            default: seg_on = 7'b0000000; // blank
        endcase
    end

    // Digit geometry (centered)
    localparam X0 = 220;
    localparam Y0 = 80;
    localparam W  = 200;
    localparam H  = 320;
    localparam T  = 28;  // segment thickness

    wire [9:0] x = hcount;
    wire [9:0] y = vcount;

    wire in_box = (x >= X0) && (x < X0 + W) && (y >= Y0) && (y < Y0 + H);
    wire [9:0] rx = x - X0;
    wire [9:0] ry = y - Y0;

    // Segment rectangles
    wire seg_a = (ry >= 0)       && (ry < T)       && (rx >= T)     && (rx < W - T);
    wire seg_b = (ry >= T)       && (ry < H/2 - T/2) && (rx >= W - T) && (rx < W);
    wire seg_c = (ry >= H/2 + T/2) && (ry < H - T) && (rx >= W - T) && (rx < W);
    wire seg_d = (ry >= H - T)   && (ry < H)       && (rx >= T)     && (rx < W - T);
    wire seg_e = (ry >= H/2 + T/2) && (ry < H - T) && (rx >= 0)     && (rx < T);
    wire seg_f = (ry >= T)       && (ry < H/2 - T/2) && (rx >= 0)     && (rx < T);
    wire seg_g = (ry >= H/2 - T/2) && (ry < H/2 + T/2) && (rx >= T) && (rx < W - T);

    wire pixel_on = in_box && (
        (seg_on[6] && seg_a) ||
        (seg_on[5] && seg_b) ||
        (seg_on[4] && seg_c) ||
        (seg_on[3] && seg_d) ||
        (seg_on[2] && seg_e) ||
        (seg_on[1] && seg_f) ||
        (seg_on[0] && seg_g)
    );

    // small border to make screen framing obvious (optional, cheap)
    wire border = (x < 4) || (x >= H_VISIBLE-4) || (y < 4) || (y >= V_VISIBLE-4);

    wire [11:0] fg = reg_fg[11:0];
    wire [11:0] bg = reg_bg[11:0];
    wire [11:0] fg_eff = inv ? bg : fg;
    wire [11:0] bg_eff = inv ? fg : bg;

    reg [11:0] rgb;
    always @(*) begin
        if (!active) begin
            rgb = 12'h000;
        end else if (!en) begin
            rgb = bg;
        end else if (pixel_on) begin
            rgb = fg_eff;
        end else if (border) begin
            rgb = fg_eff; // thin frame in fg color
        end else begin
            rgb = bg_eff;
        end
    end

    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

endmodule
