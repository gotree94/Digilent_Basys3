module clk_wiz_0(
    input  wire clk_in1,
    output wire clk_out1
);

    clk_wiz_0_clk_wiz U0 (
        .clk_in1(clk_in1),
        .clk_out1(clk_out1)
    );

endmodule
