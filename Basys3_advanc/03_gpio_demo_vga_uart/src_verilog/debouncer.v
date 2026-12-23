module debouncer #(
    parameter integer DEBNC_CLOCKS = 65536,
    parameter integer PORT_WIDTH   = 5
)(
    input  wire [PORT_WIDTH-1:0] SIGNAL_I,
    input  wire                  CLK_I,
    output wire [PORT_WIDTH-1:0] SIGNAL_O
);

    function integer ceil_log2;
        input integer value;
        integer i;
        begin
            ceil_log2 = 0;
            for (i = value - 1; i > 0; i = i >> 1)
                ceil_log2 = ceil_log2 + 1;
        end
    endfunction

    localparam integer CNTR_WIDTH = ceil_log2(DEBNC_CLOCKS);
    localparam [CNTR_WIDTH-1:0] CNTR_MAX = DEBNC_CLOCKS - 1;

    reg [CNTR_WIDTH-1:0] sig_cntrs_ary [0:PORT_WIDTH-1];
    reg [PORT_WIDTH-1:0] sig_out_reg;

    integer i;

    initial begin
        for (i = 0; i < PORT_WIDTH; i = i + 1)
            sig_cntrs_ary[i] = {CNTR_WIDTH{1'b0}};
        sig_out_reg = {PORT_WIDTH{1'b0}};
    end

    always @(posedge CLK_I) begin
        for (i = 0; i < PORT_WIDTH; i = i + 1) begin
            if (sig_cntrs_ary[i] == CNTR_MAX)
                sig_out_reg[i] <= ~sig_out_reg[i];
        end
    end

    always @(posedge CLK_I) begin
        for (i = 0; i < PORT_WIDTH; i = i + 1) begin
            if ((sig_out_reg[i] == 1'b1) ^ (SIGNAL_I[i] == 1'b1)) begin
                if (sig_cntrs_ary[i] == CNTR_MAX)
                    sig_cntrs_ary[i] <= {CNTR_WIDTH{1'b0}};
                else
                    sig_cntrs_ary[i] <= sig_cntrs_ary[i] + 1'b1;
            end
            else begin
                sig_cntrs_ary[i] <= {CNTR_WIDTH{1'b0}};
            end
        end
    end

    assign SIGNAL_O = sig_out_reg;

endmodule
