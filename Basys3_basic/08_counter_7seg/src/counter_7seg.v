`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 08: Counter + 7-Segment Display
// - Integrates: clock divider, counter, button edge detect, 7-seg scan
//
// Functions:
//   - 16-bit up counter is shown on the 4-digit 7-segment display (HEX)
//   - The same counter value is also shown on LEDs
//   - SW0 = enable (1: run, 0: pause)
//   - SW1 = speed select (0: 1 Hz, 1: 5 Hz)
//   - BTNC = manual +1 step (works when paused; also works when running)
//   - BTNU = synchronous reset
// ============================================================
module counter_7seg #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer REFRESH_HZ  = 1000,
    parameter integer SLOW_HZ     = 1,
    parameter integer FAST_HZ     = 5,
    parameter integer DEBOUNCE_MS = 20
)(
    input  wire        clk,
    input  wire        btnU,      // reset
    input  wire        btnC,      // manual step
    input  wire [15:0] sw,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an,
    output wire [15:0] led
);

    wire enable    = sw[0];
    wire speed_sel = sw[1];

    // --------------------------------------------------------
    // 1) Button synchronizer + debounce + rising edge (for BTNC)
    // --------------------------------------------------------
    reg sync_0, sync_1;
    always @(posedge clk) begin
        sync_0 <= btnC;
        sync_1 <= sync_0;
    end

    localparam integer DEBOUNCE_MAX = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam integer DB_CNT_WIDTH = $clog2(DEBOUNCE_MAX + 1);

    reg [DB_CNT_WIDTH-1:0] db_cnt;
    reg                    btn_db;
    reg                    btn_db_d;

    always @(posedge clk) begin
        if (btnU) begin
            db_cnt  <= 0;
            btn_db  <= 1'b0;
            btn_db_d <= 1'b0;
        end else begin
            btn_db_d <= btn_db;

            if (sync_1 == btn_db) begin
                db_cnt <= 0;
            end else if (db_cnt == DEBOUNCE_MAX - 1) begin
                btn_db <= sync_1;
                db_cnt <= 0;
            end else begin
                db_cnt <= db_cnt + 1'b1;
            end
        end
    end

    wire btn_step = btn_db & ~btn_db_d; // 1-cycle pulse

    // --------------------------------------------------------
    // 2) Clock divider: generate 1-cycle tick at selected speed
    // --------------------------------------------------------
    localparam integer SLOW_MAX = CLK_FREQ_HZ / SLOW_HZ;
    localparam integer FAST_MAX = CLK_FREQ_HZ / FAST_HZ;
    localparam integer TICK_CNT_WIDTH = $clog2(SLOW_MAX);

    reg [TICK_CNT_WIDTH-1:0] tick_cnt;
    reg                      tick;

    wire [TICK_CNT_WIDTH-1:0] tick_limit = speed_sel ? (FAST_MAX - 1) : (SLOW_MAX - 1);

    always @(posedge clk) begin
        if (btnU) begin
            tick_cnt <= 0;
            tick     <= 1'b0;
        end else if (tick_cnt >= tick_limit) begin
            tick_cnt <= 0;
            tick     <= 1'b1;
        end else begin
            tick_cnt <= tick_cnt + 1'b1;
            tick     <= 1'b0;
        end
    end

    // --------------------------------------------------------
    // 3) 16-bit counter
    // --------------------------------------------------------
    reg [15:0] count;

    always @(posedge clk) begin
        if (btnU) begin
            count <= 16'h0000;
        end else if (btn_step || (enable && tick)) begin
            count <= count + 1'b1;
        end
    end

    assign led = count;

    // --------------------------------------------------------
    // 4) 7-segment scan (same method as examples 06/07)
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

    reg [3:0] hex_value;
    reg [3:0] an_reg;

    always @(*) begin
        case (digit_sel)
            2'd0: begin an_reg = 4'b1110; hex_value = count[3:0];   end
            2'd1: begin an_reg = 4'b1101; hex_value = count[7:4];   end
            2'd2: begin an_reg = 4'b1011; hex_value = count[11:8];  end
            default: begin an_reg = 4'b0111; hex_value = count[15:12]; end
        endcase
    end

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

