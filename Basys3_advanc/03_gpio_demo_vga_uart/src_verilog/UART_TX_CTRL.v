module UART_TX_CTRL(
    input  wire       SEND,
    input  wire [7:0] DATA,
    input  wire       CLK,
    output wire       READY,
    output wire       UART_TX
);

    localparam [1:0] RDY      = 2'd0;
    localparam [1:0] LOAD_BIT = 2'd1;
    localparam [1:0] SEND_BIT = 2'd2;

    localparam [13:0] BIT_TMR_MAX = 14'd10416;
    localparam integer BIT_INDEX_MAX = 10;

    reg [13:0] bitTmr;
    wire       bitDone;
    reg [3:0]  bitIndex;
    reg        txBit;
    reg [9:0]  txData;
    reg [1:0]  txState;

    initial begin
        bitTmr   = 14'd0;
        bitIndex = 4'd0;
        txBit    = 1'b1;
        txData   = 10'd0;
        txState  = RDY;
    end

    always @(posedge CLK) begin
        case (txState)
            RDY: begin
                if (SEND == 1'b1)
                    txState <= LOAD_BIT;
            end
            LOAD_BIT: begin
                txState <= SEND_BIT;
            end
            SEND_BIT: begin
                if (bitDone == 1'b1) begin
                    if (bitIndex == BIT_INDEX_MAX)
                        txState <= RDY;
                    else
                        txState <= LOAD_BIT;
                end
            end
            default: begin
                txState <= RDY;
            end
        endcase
    end

    always @(posedge CLK) begin
        if (txState == RDY)
            bitTmr <= 14'd0;
        else begin
            if (bitDone == 1'b1)
                bitTmr <= 14'd0;
            else
                bitTmr <= bitTmr + 1'b1;
        end
    end

    assign bitDone = (bitTmr == BIT_TMR_MAX) ? 1'b1 : 1'b0;

    always @(posedge CLK) begin
        if (txState == RDY)
            bitIndex <= 4'd0;
        else if (txState == LOAD_BIT)
            bitIndex <= bitIndex + 1'b1;
    end

    always @(posedge CLK) begin
        if (SEND == 1'b1)
            txData <= {1'b1, DATA, 1'b0};
    end

    always @(posedge CLK) begin
        if (txState == RDY)
            txBit <= 1'b1;
        else if (txState == LOAD_BIT)
            txBit <= txData[bitIndex];
    end

    assign UART_TX = txBit;
    assign READY = (txState == RDY) ? 1'b1 : 1'b0;

endmodule
