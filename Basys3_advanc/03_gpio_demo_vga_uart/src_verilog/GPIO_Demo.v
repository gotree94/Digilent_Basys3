module GPIO_demo(
    input  wire [15:0] SW,
    input  wire [4:0]  BTN,
    input  wire        CLK,
    output wire [15:0] LED,
    output reg  [7:0]  SSEG_CA,
    output wire [3:0]  SSEG_AN,
    output wire        UART_TXD,
    output wire [3:0]  VGA_RED,
    output wire [3:0]  VGA_BLUE,
    output wire [3:0]  VGA_GREEN,
    output wire        VGA_VS,
    output wire        VGA_HS,
    inout  wire        PS2_CLK,
    inout  wire        PS2_DATA
);

    localparam [2:0] RST_REG     = 3'd0;
    localparam [2:0] LD_INIT_STR = 3'd1;
    localparam [2:0] SEND_CHAR   = 3'd2;
    localparam [2:0] RDY_LOW     = 3'd3;
    localparam [2:0] WAIT_RDY    = 3'd4;
    localparam [2:0] WAIT_BTN    = 3'd5;
    localparam [2:0] LD_BTN_STR  = 3'd6;

    localparam [26:0] TMR_CNTR_MAX = 27'd100000000;
    localparam [3:0]  TMR_VAL_MAX  = 4'd9;
    localparam [17:0] RESET_CNTR_MAX = 18'd200000;
    localparam integer MAX_STR_LEN = 27;
    localparam integer WELCOME_STR_LEN = 27;
    localparam integer BTN_STR_LEN = 24;

    reg [26:0] tmrCntr;
    reg [3:0]  tmrVal;

    reg [7:0] sendStr [0:MAX_STR_LEN-1];
    reg [5:0] strEnd;
    reg [5:0] strIndex;

    reg [3:0] btnReg;
    wire      btnDetect;

    wire       uartRdy;
    reg        uartSend;
    reg [7:0]  uartData;
    wire       uartTX;

    reg [2:0] uartState;
    wire [4:0] btnDeBnc;
    reg [17:0] reset_cntr;

    reg [7:0] WELCOME_STR [0:26];
    reg [7:0] BTN_STR [0:23];

    integer i;

    initial begin
        tmrCntr = 27'd0;
        tmrVal = 4'd0;
        strEnd = 6'd0;
        strIndex = 6'd0;
        btnReg = 4'b0000;
        uartSend = 1'b0;
        uartData = 8'h00;
        uartState = RST_REG;
        reset_cntr = 18'd0;

        WELCOME_STR[0]  = 8'h0A;
        WELCOME_STR[1]  = 8'h0D;
        WELCOME_STR[2]  = 8'h42;
        WELCOME_STR[3]  = 8'h41;
        WELCOME_STR[4]  = 8'h53;
        WELCOME_STR[5]  = 8'h59;
        WELCOME_STR[6]  = 8'h53;
        WELCOME_STR[7]  = 8'h33;
        WELCOME_STR[8]  = 8'h20;
        WELCOME_STR[9]  = 8'h47;
        WELCOME_STR[10] = 8'h50;
        WELCOME_STR[11] = 8'h49;
        WELCOME_STR[12] = 8'h4F;
        WELCOME_STR[13] = 8'h2F;
        WELCOME_STR[14] = 8'h55;
        WELCOME_STR[15] = 8'h41;
        WELCOME_STR[16] = 8'h52;
        WELCOME_STR[17] = 8'h54;
        WELCOME_STR[18] = 8'h20;
        WELCOME_STR[19] = 8'h44;
        WELCOME_STR[20] = 8'h45;
        WELCOME_STR[21] = 8'h4D;
        WELCOME_STR[22] = 8'h4F;
        WELCOME_STR[23] = 8'h21;
        WELCOME_STR[24] = 8'h0A;
        WELCOME_STR[25] = 8'h0A;
        WELCOME_STR[26] = 8'h0D;

        BTN_STR[0]  = 8'h42;
        BTN_STR[1]  = 8'h75;
        BTN_STR[2]  = 8'h74;
        BTN_STR[3]  = 8'h74;
        BTN_STR[4]  = 8'h6F;
        BTN_STR[5]  = 8'h6E;
        BTN_STR[6]  = 8'h20;
        BTN_STR[7]  = 8'h70;
        BTN_STR[8]  = 8'h72;
        BTN_STR[9]  = 8'h65;
        BTN_STR[10] = 8'h73;
        BTN_STR[11] = 8'h73;
        BTN_STR[12] = 8'h20;
        BTN_STR[13] = 8'h64;
        BTN_STR[14] = 8'h65;
        BTN_STR[15] = 8'h74;
        BTN_STR[16] = 8'h65;
        BTN_STR[17] = 8'h63;
        BTN_STR[18] = 8'h74;
        BTN_STR[19] = 8'h65;
        BTN_STR[20] = 8'h64;
        BTN_STR[21] = 8'h21;
        BTN_STR[22] = 8'h0A;
        BTN_STR[23] = 8'h0D;

        for (i = 0; i < MAX_STR_LEN; i = i + 1)
            sendStr[i] = 8'h00;
    end

    assign LED = (BTN[4] == 1'b0) ? SW : 16'h0000;
    assign SSEG_AN = (BTN[4] == 1'b0) ? btnDeBnc[3:0] : 4'b1111;

    always @(posedge CLK) begin
        if ((tmrCntr == TMR_CNTR_MAX) || (BTN[4] == 1'b1))
            tmrCntr <= 27'd0;
        else
            tmrCntr <= tmrCntr + 1'b1;
    end

    always @(posedge CLK) begin
        if (BTN[4] == 1'b1)
            tmrVal <= 4'd0;
        else if (tmrCntr == TMR_CNTR_MAX) begin
            if (tmrVal == TMR_VAL_MAX)
                tmrVal <= 4'd0;
            else
                tmrVal <= tmrVal + 1'b1;
        end
    end

    always @(*) begin
        case (tmrVal)
            4'h0: SSEG_CA = 8'b01000000;
            4'h1: SSEG_CA = 8'b01111001;
            4'h2: SSEG_CA = 8'b00100100;
            4'h3: SSEG_CA = 8'b00110000;
            4'h4: SSEG_CA = 8'b00011001;
            4'h5: SSEG_CA = 8'b00010010;
            4'h6: SSEG_CA = 8'b00000010;
            4'h7: SSEG_CA = 8'b01111000;
            4'h8: SSEG_CA = 8'b00000000;
            4'h9: SSEG_CA = 8'b00010000;
            default: SSEG_CA = 8'b11111111;
        endcase
    end

    debouncer #(
        .DEBNC_CLOCKS(65536),
        .PORT_WIDTH(5)
    ) Inst_btn_debounce (
        .SIGNAL_I(BTN),
        .CLK_I(CLK),
        .SIGNAL_O(btnDeBnc)
    );

    always @(posedge CLK) begin
        btnReg <= btnDeBnc[3:0];
    end

    assign btnDetect = ((btnReg[0] == 1'b0 && btnDeBnc[0] == 1'b1) ||
                        (btnReg[1] == 1'b0 && btnDeBnc[1] == 1'b1) ||
                        (btnReg[2] == 1'b0 && btnDeBnc[2] == 1'b1) ||
                        (btnReg[3] == 1'b0 && btnDeBnc[3] == 1'b1)) ? 1'b1 : 1'b0;

    always @(posedge CLK) begin
        if ((reset_cntr == RESET_CNTR_MAX) || (uartState != RST_REG))
            reset_cntr <= 18'd0;
        else
            reset_cntr <= reset_cntr + 1'b1;
    end

    always @(posedge CLK) begin
        if (btnDeBnc[4] == 1'b1) begin
            uartState <= RST_REG;
        end
        else begin
            case (uartState)
                RST_REG: begin
                    if (reset_cntr == RESET_CNTR_MAX)
                        uartState <= LD_INIT_STR;
                end
                LD_INIT_STR: begin
                    uartState <= SEND_CHAR;
                end
                SEND_CHAR: begin
                    uartState <= RDY_LOW;
                end
                RDY_LOW: begin
                    uartState <= WAIT_RDY;
                end
                WAIT_RDY: begin
                    if (uartRdy == 1'b1) begin
                        if (strEnd == strIndex)
                            uartState <= WAIT_BTN;
                        else
                            uartState <= SEND_CHAR;
                    end
                end
                WAIT_BTN: begin
                    if (btnDetect == 1'b1)
                        uartState <= LD_BTN_STR;
                end
                LD_BTN_STR: begin
                    uartState <= SEND_CHAR;
                end
                default: begin
                    uartState <= RST_REG;
                end
            endcase
        end
    end

    always @(posedge CLK) begin
        if (uartState == LD_INIT_STR) begin
            for (i = 0; i < WELCOME_STR_LEN; i = i + 1)
                sendStr[i] <= WELCOME_STR[i];
            strEnd <= WELCOME_STR_LEN[5:0];
        end
        else if (uartState == LD_BTN_STR) begin
            for (i = 0; i < BTN_STR_LEN; i = i + 1)
                sendStr[i] <= BTN_STR[i];
            strEnd <= BTN_STR_LEN[5:0];
        end
    end

    always @(posedge CLK) begin
        if ((uartState == LD_INIT_STR) || (uartState == LD_BTN_STR))
            strIndex <= 6'd0;
        else if (uartState == SEND_CHAR)
            strIndex <= strIndex + 1'b1;
    end

    always @(posedge CLK) begin
        if (uartState == SEND_CHAR) begin
            uartSend <= 1'b1;
            uartData <= sendStr[strIndex];
        end
        else begin
            uartSend <= 1'b0;
        end
    end

    UART_TX_CTRL Inst_UART_TX_CTRL (
        .SEND(uartSend),
        .DATA(uartData),
        .CLK(CLK),
        .READY(uartRdy),
        .UART_TX(uartTX)
    );

    assign UART_TXD = uartTX;

    vga_ctrl Inst_vga_ctrl (
        .CLK_I(CLK),
        .VGA_HS_O(VGA_HS),
        .VGA_VS_O(VGA_VS),
        .VGA_RED_O(VGA_RED),
        .VGA_BLUE_O(VGA_BLUE),
        .VGA_GREEN_O(VGA_GREEN),
        .PS2_CLK(PS2_CLK),
        .PS2_DATA(PS2_DATA)
    );

endmodule
