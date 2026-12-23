module vga_ctrl(
    input  wire       CLK_I,
    output wire       VGA_HS_O,
    output wire       VGA_VS_O,
    output wire [3:0] VGA_RED_O,
    output wire [3:0] VGA_BLUE_O,
    output wire [3:0] VGA_GREEN_O,
    inout  wire       PS2_CLK,
    inout  wire       PS2_DATA
);

    localparam integer FRAME_WIDTH  = 1280;
    localparam integer FRAME_HEIGHT = 1024;
    localparam integer H_FP = 48;
    localparam integer H_PW = 112;
    localparam integer H_MAX = 1688;
    localparam integer V_FP = 1;
    localparam integer V_PW = 3;
    localparam integer V_MAX = 1066;
    localparam H_POL = 1'b1;
    localparam V_POL = 1'b1;

    wire pxl_clk;
    wire active;

    reg [11:0] h_cntr_reg;
    reg [11:0] v_cntr_reg;
    reg [11:0] h_cntr_reg_dly;
    reg [11:0] v_cntr_reg_dly;

    reg h_sync_reg;
    reg v_sync_reg;
    reg h_sync_reg_dly;
    reg v_sync_reg_dly;

    wire [3:0] vga_red_cmb;
    wire [3:0] vga_green_cmb;
    wire [3:0] vga_blue_cmb;
    reg  [3:0] vga_red;
    reg  [3:0] vga_green;
    reg  [3:0] vga_blue;
    reg  [3:0] vga_red_reg;
    reg  [3:0] vga_green_reg;
    reg  [3:0] vga_blue_reg;

    wire [11:0] MOUSE_X_POS;
    wire [11:0] MOUSE_Y_POS;
    reg  [11:0] MOUSE_X_POS_REG;
    reg  [11:0] MOUSE_Y_POS_REG;

    wire [3:0] mouse_cursor_red;
    wire [3:0] mouse_cursor_blue;
    wire [3:0] mouse_cursor_green;
    wire       enable_mouse_display;
    reg  [3:0] mouse_cursor_red_dly;
    reg  [3:0] mouse_cursor_blue_dly;
    reg  [3:0] mouse_cursor_green_dly;
    reg        enable_mouse_display_dly;

    reg  [27:0] cntDyn;
    wire [11:0] intHcnt;
    wire [11:0] intVcnt;
    wire [3:0] bg_red;
    wire [3:0] bg_blue;
    wire [3:0] bg_green;
    reg  [3:0] bg_red_dly;
    reg  [3:0] bg_green_dly;
    reg  [3:0] bg_blue_dly;

    initial begin
        h_cntr_reg = 12'd0;
        v_cntr_reg = 12'd0;
        h_cntr_reg_dly = 12'd0;
        v_cntr_reg_dly = 12'd0;
        h_sync_reg = ~H_POL;
        v_sync_reg = ~V_POL;
        h_sync_reg_dly = ~H_POL;
        v_sync_reg_dly = ~V_POL;
        vga_red_reg = 4'd0;
        vga_green_reg = 4'd0;
        vga_blue_reg = 4'd0;
        MOUSE_X_POS_REG = 12'd0;
        MOUSE_Y_POS_REG = 12'd0;
        mouse_cursor_red_dly = 4'd0;
        mouse_cursor_blue_dly = 4'd0;
        mouse_cursor_green_dly = 4'd0;
        enable_mouse_display_dly = 1'b0;
        cntDyn = 28'd0;
        bg_red_dly = 4'd0;
        bg_green_dly = 4'd0;
        bg_blue_dly = 4'd0;
    end

    clk_wiz_0 clk_wiz_0_inst (
        .clk_in1(CLK_I),
        .clk_out1(pxl_clk)
    );

    MouseCtl #(
        .SYSCLK_FREQUENCY_HZ(108000000),
        .CHECK_PERIOD_MS(500),
        .TIMEOUT_PERIOD_MS(100)
    ) Inst_MouseCtl (
        .clk(pxl_clk),
        .rst(1'b0),
        .xpos(MOUSE_X_POS),
        .ypos(MOUSE_Y_POS),
        .zpos(),
        .left(),
        .middle(),
        .right(),
        .new_event(),
        .value(12'h000),
        .setx(1'b0),
        .sety(1'b0),
        .setmax_x(1'b0),
        .setmax_y(1'b0),
        .ps2_clk(PS2_CLK),
        .ps2_data(PS2_DATA)
    );

    always @(posedge pxl_clk) begin
        if (h_cntr_reg == (H_MAX - 1))
            h_cntr_reg <= 12'd0;
        else
            h_cntr_reg <= h_cntr_reg + 1'b1;
    end

    always @(posedge pxl_clk) begin
        if ((h_cntr_reg == (H_MAX - 1)) && (v_cntr_reg == (V_MAX - 1)))
            v_cntr_reg <= 12'd0;
        else if (h_cntr_reg == (H_MAX - 1))
            v_cntr_reg <= v_cntr_reg + 1'b1;
    end

    always @(posedge pxl_clk) begin
        if ((h_cntr_reg >= (H_FP + FRAME_WIDTH - 1)) && (h_cntr_reg < (H_FP + FRAME_WIDTH + H_PW - 1)))
            h_sync_reg <= H_POL;
        else
            h_sync_reg <= ~H_POL;
    end

    always @(posedge pxl_clk) begin
        if ((v_cntr_reg >= (V_FP + FRAME_HEIGHT - 1)) && (v_cntr_reg < (V_FP + FRAME_HEIGHT + V_PW - 1)))
            v_sync_reg <= V_POL;
        else
            v_sync_reg <= ~V_POL;
    end

    assign active = ((h_cntr_reg_dly < FRAME_WIDTH) && (v_cntr_reg_dly < FRAME_HEIGHT)) ? 1'b1 : 1'b0;

    always @(posedge pxl_clk) begin
        if (v_sync_reg == V_POL) begin
            MOUSE_X_POS_REG <= MOUSE_X_POS;
            MOUSE_Y_POS_REG <= MOUSE_Y_POS;
        end
    end

    always @(posedge pxl_clk) begin
        cntDyn <= cntDyn + 1'b1;
    end

    assign intHcnt = h_cntr_reg;
    assign intVcnt = v_cntr_reg;

    wire [15:0] bg_red16;
    wire [15:0] bg_green16;
    wire [15:0] bg_blue16;
    assign bg_red16   = (16'd0 - {4'd0, intVcnt} - {4'd0, intHcnt} - {8'd0, cntDyn[27:20]});
    assign bg_green16 = ({4'd0, intHcnt} - {8'd0, cntDyn[27:20]});
    assign bg_blue16  = ({4'd0, intVcnt} - {8'd0, cntDyn[27:20]});
    assign bg_red   = bg_red16[7:4];
    assign bg_green = bg_green16[7:4];
    assign bg_blue  = bg_blue16[7:4];

    MouseDisplay Inst_MouseDisplay (
        .pixel_clk(pxl_clk),
        .xpos(MOUSE_X_POS_REG),
        .ypos(MOUSE_Y_POS_REG),
        .hcount(h_cntr_reg),
        .vcount(v_cntr_reg),
        .enable_mouse_display_out(enable_mouse_display),
        .red_out(mouse_cursor_red),
        .green_out(mouse_cursor_green),
        .blue_out(mouse_cursor_blue)
    );

    always @(posedge pxl_clk) begin
        bg_red_dly <= bg_red;
        bg_green_dly <= bg_green;
        bg_blue_dly <= bg_blue;

        mouse_cursor_red_dly <= mouse_cursor_red;
        mouse_cursor_blue_dly <= mouse_cursor_blue;
        mouse_cursor_green_dly <= mouse_cursor_green;

        enable_mouse_display_dly <= enable_mouse_display;

        h_cntr_reg_dly <= h_cntr_reg;
        v_cntr_reg_dly <= v_cntr_reg;
    end

    always @(*) begin
        if (enable_mouse_display_dly == 1'b1) begin
            vga_red   = mouse_cursor_red_dly;
            vga_green = mouse_cursor_green_dly;
            vga_blue  = mouse_cursor_blue_dly;
        end
        else begin
            vga_red   = bg_red_dly;
            vga_green = bg_green_dly;
            vga_blue  = bg_blue_dly;
        end
    end

    assign vga_red_cmb   = ({4{active}} & vga_red);
    assign vga_green_cmb = ({4{active}} & vga_green);
    assign vga_blue_cmb  = ({4{active}} & vga_blue);

    always @(posedge pxl_clk) begin
        v_sync_reg_dly <= v_sync_reg;
        h_sync_reg_dly <= h_sync_reg;
        vga_red_reg    <= vga_red_cmb;
        vga_green_reg  <= vga_green_cmb;
        vga_blue_reg   <= vga_blue_cmb;
    end

    assign VGA_HS_O    = h_sync_reg_dly;
    assign VGA_VS_O    = v_sync_reg_dly;
    assign VGA_RED_O   = vga_red_reg;
    assign VGA_GREEN_O = vga_green_reg;
    assign VGA_BLUE_O  = vga_blue_reg;

endmodule
