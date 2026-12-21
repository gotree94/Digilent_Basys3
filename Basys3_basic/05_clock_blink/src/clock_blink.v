`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 05: Clock Divider Blink
// - Divides the 100 MHz clock to generate a 1 Hz tick
// - Blinks LED0 at about 1 Hz
// - Also shows a binary counter on LED7:0
//
// Demonstrates: counter-based clock divider, sequential logic, reset
// BTNU is used as active-high synchronous reset.
// ============================================================
module clock_blink #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer BLINK_HZ    = 1
)(
    input  wire       clk,
    input  wire       btnU,      // reset
    output wire [15:0] led
);

    // Toggle every half period: 100MHz / (2 * 1Hz) = 50,000,000 cycles
    localparam integer HALF_PERIOD = CLK_FREQ_HZ / (2 * BLINK_HZ);
    localparam integer CNT_WIDTH   = $clog2(HALF_PERIOD);

    reg [CNT_WIDTH-1:0] div_cnt;
    reg                 blink;
    reg [7:0]           sec_counter;

    always @(posedge clk) begin
        if (btnU) begin
            div_cnt     <= 0;
            blink       <= 1'b0;
            sec_counter <= 8'd0;
        end else if (div_cnt == HALF_PERIOD - 1) begin
            div_cnt <= 0;
            blink   <= ~blink;
            // Count up on each rising edge of blink (every full second)
            if (blink == 1'b0)
                sec_counter <= sec_counter + 1'b1;
        end else begin
            div_cnt <= div_cnt + 1'b1;
        end
    end

    assign led[0]    = blink;       // blinking LED
    assign led[7:1]  = sec_counter[6:0];
    assign led[15:8] = {7'b0, sec_counter[7]};

endmodule
