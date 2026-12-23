module MouseCtl #(
    parameter integer SYSCLK_FREQUENCY_HZ = 100000000,
    parameter integer CHECK_PERIOD_MS     = 500,
    parameter integer TIMEOUT_PERIOD_MS   = 100
)(
    input  wire        clk,
    input  wire        rst,
    output reg  [11:0] xpos,
    output reg  [11:0] ypos,
    output reg  [3:0]  zpos,
    output reg         left,
    output reg         middle,
    output reg         right,
    output reg         new_event,
    input  wire [11:0] value,
    input  wire        setx,
    input  wire        sety,
    input  wire        setmax_x,
    input  wire        setmax_y,
    inout  wire        ps2_clk,
    inout  wire        ps2_data
);

    localparam [7:0] FA = 8'hFA;
    localparam [7:0] FF = 8'hFF;
    localparam [7:0] AA = 8'hAA;
    localparam [7:0] OO = 8'h00;

    localparam [7:0] READ_ID          = 8'hF2;
    localparam [7:0] ENABLE_REPORTING = 8'hF4;
    localparam [7:0] SET_RESOLUTION   = 8'hE8;
    localparam [7:0] RESOLUTION       = 8'h03;
    localparam [7:0] SET_SAMPLE_RATE  = 8'hF3;
    localparam [7:0] SAMPLE_RATE      = 8'h28;

    localparam [11:0] DEFAULT_MAX_X = 12'h4FF;
    localparam [11:0] DEFAULT_MAX_Y = 12'h3FF;

    localparam integer CHECK_PERIOD_CLOCKS   = (CHECK_PERIOD_MS * 1000000) / (1000000000 / SYSCLK_FREQUENCY_HZ);
    localparam integer TIMEOUT_PERIOD_CLOCKS = (TIMEOUT_PERIOD_MS * 1000000) / (1000000000 / SYSCLK_FREQUENCY_HZ);

    localparam [5:0] s_reset                         = 6'd0;
    localparam [5:0] s_reset_wait_ack                = 6'd1;
    localparam [5:0] s_reset_wait_bat_completion     = 6'd2;
    localparam [5:0] s_reset_wait_id                 = 6'd3;
    localparam [5:0] s_reset_set_sample_rate_200     = 6'd4;
    localparam [5:0] s_reset_set_sample_rate_200_wait_ack = 6'd5;
    localparam [5:0] s_reset_send_sample_rate_200    = 6'd6;
    localparam [5:0] s_reset_send_sample_rate_200_wait_ack = 6'd7;
    localparam [5:0] s_reset_set_sample_rate_100     = 6'd8;
    localparam [5:0] s_reset_set_sample_rate_100_wait_ack = 6'd9;
    localparam [5:0] s_reset_send_sample_rate_100    = 6'd10;
    localparam [5:0] s_reset_send_sample_rate_100_wait_ack = 6'd11;
    localparam [5:0] s_reset_set_sample_rate_80      = 6'd12;
    localparam [5:0] s_reset_set_sample_rate_80_wait_ack = 6'd13;
    localparam [5:0] s_reset_send_sample_rate_80     = 6'd14;
    localparam [5:0] s_reset_send_sample_rate_80_wait_ack = 6'd15;
    localparam [5:0] s_reset_read_id                 = 6'd16;
    localparam [5:0] s_reset_read_id_wait_ack        = 6'd17;
    localparam [5:0] s_reset_read_id_wait_id         = 6'd18;
    localparam [5:0] s_reset_set_resolution          = 6'd19;
    localparam [5:0] s_reset_set_resolution_wait_ack = 6'd20;
    localparam [5:0] s_reset_send_resolution         = 6'd21;
    localparam [5:0] s_reset_send_resolution_wait_ack = 6'd22;
    localparam [5:0] s_reset_set_sample_rate_40      = 6'd23;
    localparam [5:0] s_reset_set_sample_rate_40_wait_ack = 6'd24;
    localparam [5:0] s_reset_send_sample_rate_40     = 6'd25;
    localparam [5:0] s_reset_send_sample_rate_40_wait_ack = 6'd26;
    localparam [5:0] s_reset_enable_reporting        = 6'd27;
    localparam [5:0] s_reset_enable_reporting_wait_ack = 6'd28;
    localparam [5:0] s_read_byte_1                   = 6'd29;
    localparam [5:0] s_read_byte_2                   = 6'd30;
    localparam [5:0] s_read_byte_3                   = 6'd31;
    localparam [5:0] s_read_byte_4                   = 6'd32;
    localparam [5:0] s_check_read_id                 = 6'd33;
    localparam [5:0] s_check_read_id_wait_ack        = 6'd34;
    localparam [5:0] s_check_read_id_wait_id         = 6'd35;
    localparam [5:0] s_mark_new_event                = 6'd36;

    reg        haswheel;
    reg [11:0] x_pos;
    reg [11:0] y_pos;
    reg        x_overflow;
    reg        y_overflow;
    reg        x_sign;
    reg        y_sign;
    reg [7:0]  x_inc;
    reg [7:0]  y_inc;
    reg        x_new;
    reg        y_new;
    reg [11:0] x_max;
    reg [11:0] y_max;
    reg        left_down;
    reg        middle_down;
    reg        right_down;
    reg [5:0]  state;

    wire       read_data;
    wire       err_ps2;
    wire [7:0] rx_data;
    reg  [7:0] tx_data;
    reg        write_data;

    reg [31:0] periodic_check_cnt;
    reg        reset_periodic_check_cnt;
    wire       periodic_check_tick;

    reg [31:0] timeout_cnt;
    reg        reset_timeout_cnt;
    wire       timeout;

    Ps2Interface Inst_Ps2Interface (
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .clk(clk),
        .rst(rst),
        .tx_data(tx_data),
        .write_data(write_data),
        .rx_data(rx_data),
        .read_data(read_data),
        .busy(),
        .err(err_ps2)
    );

    always @(posedge clk) begin
        if (reset_periodic_check_cnt == 1'b1)
            periodic_check_cnt <= 0;
        else if (periodic_check_cnt == (CHECK_PERIOD_CLOCKS - 1))
            periodic_check_cnt <= 0;
        else
            periodic_check_cnt <= periodic_check_cnt + 1;
    end

    assign periodic_check_tick = (periodic_check_cnt == (CHECK_PERIOD_CLOCKS - 1)) ? 1'b1 : 1'b0;

    always @(posedge clk) begin
        if (reset_timeout_cnt == 1'b1)
            timeout_cnt <= 0;
        else if (timeout_cnt == (TIMEOUT_PERIOD_CLOCKS - 1))
            timeout_cnt <= (TIMEOUT_PERIOD_CLOCKS - 1);
        else
            timeout_cnt <= timeout_cnt + 1;
    end

    assign timeout = (timeout_cnt == (TIMEOUT_PERIOD_CLOCKS - 1)) ? 1'b1 : 1'b0;

    always @(posedge clk) begin
        left   <= left_down;
        middle <= middle_down;
        right  <= right_down;
        xpos   <= x_pos;
        ypos   <= y_pos;
    end

    always @(posedge clk) begin
        reg [11:0] x_inter;
        reg [11:0] inc;
        if (setx == 1'b1) begin
            x_pos <= value;
        end
        else if (x_new == 1'b1) begin
            if (x_sign == 1'b1) begin
                if (x_overflow == 1'b1)
                    inc = 12'b111000000000;
                else
                    inc = {4'b1111, x_inc};
                x_inter = x_pos + inc;
                if (x_inter[11] == 1'b1)
                    x_pos <= 12'd0;
                else
                    x_pos <= x_inter;
            end
            else begin
                if (x_overflow == 1'b1)
                    inc = 12'b000100000000;
                else
                    inc = {4'b0000, x_inc};
                x_inter = x_pos + inc;
                if (x_inter > x_max)
                    x_pos <= x_max;
                else
                    x_pos <= x_inter;
            end
        end
    end

    always @(posedge clk) begin
        reg [11:0] y_inter;
        reg [11:0] inc;
        if (sety == 1'b1) begin
            y_pos <= value;
        end
        else if (y_new == 1'b1) begin
            if (y_sign == 1'b1) begin
                if (y_overflow == 1'b1)
                    inc = 12'b111100000000;
                else
                    inc = {4'b1111, y_inc};
                y_inter = y_pos + inc;
                if (y_inter[11] == 1'b1)
                    y_pos <= 12'd0;
                else
                    y_pos <= y_inter;
            end
            else begin
                if (y_overflow == 1'b1)
                    inc = 12'b000100000000;
                else
                    inc = {4'b0000, y_inc};
                y_inter = y_pos + inc;
                if (y_inter > y_max)
                    y_pos <= y_max;
                else
                    y_pos <= y_inter;
            end
        end
    end

    always @(posedge clk) begin
        if (rst == 1'b1)
            x_max <= DEFAULT_MAX_X;
        else if (setmax_x == 1'b1)
            x_max <= value;
    end

    always @(posedge clk) begin
        if (rst == 1'b1)
            y_max <= DEFAULT_MAX_Y;
        else if (setmax_y == 1'b1)
            y_max <= value;
    end

    always @(posedge clk) begin
        if (rst == 1'b1) begin
            state <= s_reset;
            haswheel <= 1'b0;
            x_overflow <= 1'b0;
            y_overflow <= 1'b0;
            x_sign <= 1'b0;
            y_sign <= 1'b0;
            x_inc <= 8'd0;
            y_inc <= 8'd0;
            x_new <= 1'b0;
            y_new <= 1'b0;
            new_event <= 1'b0;
            left_down <= 1'b0;
            middle_down <= 1'b0;
            right_down <= 1'b0;
            reset_periodic_check_cnt <= 1'b1;
            reset_timeout_cnt <= 1'b1;
            tx_data <= 8'h00;
            write_data <= 1'b0;
            zpos <= 4'd0;
        end
        else begin
            write_data <= 1'b0;
            x_new <= 1'b0;
            y_new <= 1'b0;

            case (state)
                s_reset: begin
                    haswheel <= 1'b0;
                    x_overflow <= 1'b0;
                    y_overflow <= 1'b0;
                    x_sign <= 1'b0;
                    y_sign <= 1'b0;
                    x_inc <= 8'd0;
                    y_inc <= 8'd0;
                    x_new <= 1'b0;
                    y_new <= 1'b0;
                    left_down <= 1'b0;
                    middle_down <= 1'b0;
                    right_down <= 1'b0;
                    tx_data <= FF;
                    write_data <= 1'b1;
                    reset_periodic_check_cnt <= 1'b1;
                    reset_timeout_cnt <= 1'b1;
                    state <= s_reset_wait_ack;
                end

                s_reset_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_wait_bat_completion;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_wait_bat_completion: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == AA) state <= s_reset_wait_id;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_wait_id: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == OO) state <= s_reset_set_sample_rate_200;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_set_sample_rate_200: begin
                    tx_data <= SET_SAMPLE_RATE;
                    write_data <= 1'b1;
                    state <= s_reset_set_sample_rate_200_wait_ack;
                end
                s_reset_set_sample_rate_200_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_send_sample_rate_200;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_send_sample_rate_200: begin
                    tx_data <= 8'hC8;
                    write_data <= 1'b1;
                    state <= s_reset_send_sample_rate_200_wait_ack;
                end
                s_reset_send_sample_rate_200_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_set_sample_rate_100;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_set_sample_rate_100: begin
                    tx_data <= SET_SAMPLE_RATE;
                    write_data <= 1'b1;
                    state <= s_reset_set_sample_rate_100_wait_ack;
                end
                s_reset_set_sample_rate_100_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_send_sample_rate_100;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_send_sample_rate_100: begin
                    tx_data <= 8'h64;
                    write_data <= 1'b1;
                    state <= s_reset_send_sample_rate_100_wait_ack;
                end
                s_reset_send_sample_rate_100_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_set_sample_rate_80;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_set_sample_rate_80: begin
                    tx_data <= SET_SAMPLE_RATE;
                    write_data <= 1'b1;
                    state <= s_reset_set_sample_rate_80_wait_ack;
                end
                s_reset_set_sample_rate_80_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_send_sample_rate_80;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_send_sample_rate_80: begin
                    tx_data <= 8'h50;
                    write_data <= 1'b1;
                    state <= s_reset_send_sample_rate_80_wait_ack;
                end
                s_reset_send_sample_rate_80_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_read_id;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_read_id: begin
                    tx_data <= READ_ID;
                    write_data <= 1'b1;
                    state <= s_reset_read_id_wait_ack;
                end
                s_reset_read_id_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_read_id_wait_id;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_read_id_wait_id: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == 8'h00) begin
                            haswheel <= 1'b0;
                            state <= s_reset_set_resolution;
                        end
                        else if (rx_data == 8'h03) begin
                            haswheel <= 1'b1;
                            state <= s_reset_set_resolution;
                        end
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_set_resolution: begin
                    tx_data <= SET_RESOLUTION;
                    write_data <= 1'b1;
                    state <= s_reset_set_resolution_wait_ack;
                end
                s_reset_set_resolution_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_send_resolution;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_send_resolution: begin
                    tx_data <= RESOLUTION;
                    write_data <= 1'b1;
                    state <= s_reset_send_resolution_wait_ack;
                end
                s_reset_send_resolution_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_set_sample_rate_40;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_set_sample_rate_40: begin
                    tx_data <= SET_SAMPLE_RATE;
                    write_data <= 1'b1;
                    state <= s_reset_set_sample_rate_40_wait_ack;
                end
                s_reset_set_sample_rate_40_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_send_sample_rate_40;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end
                s_reset_send_sample_rate_40: begin
                    tx_data <= SAMPLE_RATE;
                    write_data <= 1'b1;
                    state <= s_reset_send_sample_rate_40_wait_ack;
                end
                s_reset_send_sample_rate_40_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_reset_enable_reporting;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_reset_enable_reporting: begin
                    tx_data <= ENABLE_REPORTING;
                    write_data <= 1'b1;
                    state <= s_reset_enable_reporting_wait_ack;
                end
                s_reset_enable_reporting_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_read_byte_1;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                end

                s_read_byte_1: begin
                    reset_periodic_check_cnt <= 1'b0;
                    new_event <= 1'b0;
                    zpos <= 4'd0;
                    if (read_data == 1'b1) begin
                        left_down <= rx_data[0];
                        middle_down <= rx_data[2];
                        right_down <= rx_data[1];
                        x_sign <= rx_data[4];
                        y_sign <= ~rx_data[5];
                        x_overflow <= rx_data[6];
                        y_overflow <= rx_data[7];
                        state <= s_read_byte_2;
                    end
                    else if (periodic_check_tick == 1'b1) begin
                        state <= s_check_read_id;
                    end
                end

                s_read_byte_2: begin
                    if (read_data == 1'b1) begin
                        x_inc <= rx_data;
                        x_new <= 1'b1;
                        state <= s_read_byte_3;
                    end
                    else if (periodic_check_tick == 1'b1) begin
                        state <= s_check_read_id;
                    end
                    else if (err_ps2 == 1'b1) begin
                        state <= s_reset;
                    end
                end

                s_read_byte_3: begin
                    if (read_data == 1'b1) begin
                        if (rx_data != 8'h00) begin
                            y_inc <= (~rx_data) + 8'b00000001;
                            y_new <= 1'b1;
                        end
                        if (haswheel == 1'b1)
                            state <= s_read_byte_4;
                        else
                            state <= s_mark_new_event;
                    end
                    else if (periodic_check_tick == 1'b1) begin
                        state <= s_check_read_id;
                    end
                    else if (err_ps2 == 1'b1) begin
                        state <= s_reset;
                    end
                end

                s_read_byte_4: begin
                    if (read_data == 1'b1) begin
                        zpos <= rx_data[3:0];
                        state <= s_mark_new_event;
                    end
                    else if (periodic_check_tick == 1'b1) begin
                        state <= s_check_read_id;
                    end
                    else if (err_ps2 == 1'b1) begin
                        state <= s_reset;
                    end
                end

                s_check_read_id: begin
                    reset_timeout_cnt <= 1'b0;
                    tx_data <= READ_ID;
                    write_data <= 1'b1;
                    state <= s_check_read_id_wait_ack;
                end
                s_check_read_id_wait_ack: begin
                    if (read_data == 1'b1) begin
                        if (rx_data == FA) state <= s_check_read_id_wait_id;
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                    else if (timeout == 1'b1) state <= s_reset;
                end
                s_check_read_id_wait_id: begin
                    if (read_data == 1'b1) begin
                        if ((rx_data == 8'h00) || (rx_data == 8'h03)) begin
                            reset_timeout_cnt <= 1'b1;
                            state <= s_read_byte_1;
                        end
                        else state <= s_reset;
                    end
                    else if (err_ps2 == 1'b1) state <= s_reset;
                    else if (timeout == 1'b1) state <= s_reset;
                end

                s_mark_new_event: begin
                    new_event <= 1'b1;
                    state <= s_read_byte_1;
                end

                default: begin
                    state <= s_reset;
                end
            endcase
        end
    end

endmodule
