module Ps2Interface(
    inout  wire       ps2_clk,
    inout  wire       ps2_data,
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] tx_data,
    input  wire       write_data,
    output reg  [7:0] rx_data,
    output reg        read_data,
    output wire       busy,
    output reg        err
);

    localparam [13:0] DELAY_100US = 14'd10000;
    localparam [10:0] DELAY_20US  = 11'd2000;
    localparam [6:0]  DELAY_63CLK = 7'd127;
    localparam [3:0]  DEBOUNCE_DELAY = 4'b1111;
    localparam [3:0]  NUMBITS = 4'd11;
    localparam integer PARITY_BIT = 9;

    localparam [4:0] idle                    = 5'd0;
    localparam [4:0] rx_clk_h                = 5'd1;
    localparam [4:0] rx_down_edge            = 5'd2;
    localparam [4:0] rx_clk_l                = 5'd3;
    localparam [4:0] rx_error_parity         = 5'd4;
    localparam [4:0] rx_data_ready           = 5'd5;
    localparam [4:0] tx_force_clk_l          = 5'd6;
    localparam [4:0] tx_bring_data_down      = 5'd7;
    localparam [4:0] tx_release_clk          = 5'd8;
    localparam [4:0] tx_first_wait_down_edge = 5'd9;
    localparam [4:0] tx_clk_l                = 5'd10;
    localparam [4:0] tx_wait_up_edge         = 5'd11;
    localparam [4:0] tx_clk_h                = 5'd12;
    localparam [4:0] tx_wait_up_edge_before_ack = 5'd13;
    localparam [4:0] tx_wait_ack             = 5'd14;
    localparam [4:0] tx_received_ack         = 5'd15;
    localparam [4:0] tx_error_no_ack         = 5'd16;

    reg [13:0] delay_100us_count;
    reg [10:0] delay_20us_count;
    reg [6:0]  delay_63clk_count;
    reg        delay_100us_done;
    reg        delay_20us_done;
    reg        delay_63clk_done;
    reg        delay_100us_counter_enable;
    reg        delay_20us_counter_enable;
    reg        delay_63clk_counter_enable;

    reg        ps2_clk_s;
    reg        ps2_data_s;
    reg        ps2_clk_h;
    reg        ps2_data_h;

    reg [4:0]  state;
    reg [10:0] frame;
    reg [3:0]  bit_count;
    reg        reset_bit_count;
    reg        shift_frame;
    wire       rx_parity;
    wire       tx_parity;
    reg        load_tx_data;
    reg        load_rx_data;

    reg        ps2_clk_clean;
    reg        ps2_data_clean;
    reg [3:0]  clk_count;
    reg [3:0]  data_count;
    reg        clk_inter;
    reg        data_inter;

    reg [0:0] parityrom [0:255];

    initial begin
        delay_100us_count = 14'd0;
        delay_20us_count = 11'd0;
        delay_63clk_count = 7'd0;
        delay_100us_done = 1'b0;
        delay_20us_done = 1'b0;
        delay_63clk_done = 1'b0;
        delay_100us_counter_enable = 1'b0;
        delay_20us_counter_enable = 1'b0;
        delay_63clk_counter_enable = 1'b0;
        ps2_clk_s = 1'b1;
        ps2_data_s = 1'b1;
        ps2_clk_h = 1'b1;
        ps2_data_h = 1'b1;
        state = idle;
        frame = 11'd0;
        bit_count = 4'd0;
        reset_bit_count = 1'b0;
        shift_frame = 1'b0;
        load_tx_data = 1'b0;
        load_rx_data = 1'b0;
        ps2_clk_clean = 1'b1;
        ps2_data_clean = 1'b1;
        clk_count = 4'd0;
        data_count = 4'd0;
        clk_inter = 1'b1;
        data_inter = 1'b1;
        rx_data = 8'h00;
        read_data = 1'b0;
        err = 1'b0;

        parityrom[0]=1; parityrom[1]=0; parityrom[2]=0; parityrom[3]=1; parityrom[4]=0; parityrom[5]=1; parityrom[6]=1; parityrom[7]=0;
        parityrom[8]=0; parityrom[9]=1; parityrom[10]=1; parityrom[11]=0; parityrom[12]=1; parityrom[13]=0; parityrom[14]=0; parityrom[15]=1;
        parityrom[16]=0; parityrom[17]=1; parityrom[18]=1; parityrom[19]=0; parityrom[20]=1; parityrom[21]=0; parityrom[22]=0; parityrom[23]=1;
        parityrom[24]=1; parityrom[25]=0; parityrom[26]=0; parityrom[27]=1; parityrom[28]=0; parityrom[29]=1; parityrom[30]=1; parityrom[31]=0;
        parityrom[32]=0; parityrom[33]=1; parityrom[34]=1; parityrom[35]=0; parityrom[36]=1; parityrom[37]=0; parityrom[38]=0; parityrom[39]=1;
        parityrom[40]=1; parityrom[41]=0; parityrom[42]=0; parityrom[43]=1; parityrom[44]=0; parityrom[45]=1; parityrom[46]=1; parityrom[47]=0;
        parityrom[48]=1; parityrom[49]=0; parityrom[50]=0; parityrom[51]=1; parityrom[52]=0; parityrom[53]=1; parityrom[54]=1; parityrom[55]=0;
        parityrom[56]=0; parityrom[57]=1; parityrom[58]=1; parityrom[59]=0; parityrom[60]=1; parityrom[61]=0; parityrom[62]=0; parityrom[63]=1;
        parityrom[64]=0; parityrom[65]=1; parityrom[66]=1; parityrom[67]=0; parityrom[68]=1; parityrom[69]=0; parityrom[70]=0; parityrom[71]=1;
        parityrom[72]=1; parityrom[73]=0; parityrom[74]=0; parityrom[75]=1; parityrom[76]=0; parityrom[77]=1; parityrom[78]=1; parityrom[79]=0;
        parityrom[80]=1; parityrom[81]=0; parityrom[82]=0; parityrom[83]=1; parityrom[84]=0; parityrom[85]=1; parityrom[86]=1; parityrom[87]=0;
        parityrom[88]=0; parityrom[89]=1; parityrom[90]=1; parityrom[91]=0; parityrom[92]=1; parityrom[93]=0; parityrom[94]=0; parityrom[95]=1;
        parityrom[96]=1; parityrom[97]=0; parityrom[98]=0; parityrom[99]=1; parityrom[100]=0; parityrom[101]=1; parityrom[102]=1; parityrom[103]=0;
        parityrom[104]=0; parityrom[105]=1; parityrom[106]=1; parityrom[107]=0; parityrom[108]=1; parityrom[109]=0; parityrom[110]=0; parityrom[111]=1;
        parityrom[112]=0; parityrom[113]=1; parityrom[114]=1; parityrom[115]=0; parityrom[116]=1; parityrom[117]=0; parityrom[118]=0; parityrom[119]=1;
        parityrom[120]=1; parityrom[121]=0; parityrom[122]=0; parityrom[123]=1; parityrom[124]=0; parityrom[125]=1; parityrom[126]=1; parityrom[127]=0;
        parityrom[128]=0; parityrom[129]=1; parityrom[130]=1; parityrom[131]=0; parityrom[132]=1; parityrom[133]=0; parityrom[134]=0; parityrom[135]=1;
        parityrom[136]=1; parityrom[137]=0; parityrom[138]=0; parityrom[139]=1; parityrom[140]=0; parityrom[141]=1; parityrom[142]=1; parityrom[143]=0;
        parityrom[144]=1; parityrom[145]=0; parityrom[146]=0; parityrom[147]=1; parityrom[148]=0; parityrom[149]=1; parityrom[150]=1; parityrom[151]=0;
        parityrom[152]=0; parityrom[153]=1; parityrom[154]=1; parityrom[155]=0; parityrom[156]=1; parityrom[157]=0; parityrom[158]=0; parityrom[159]=1;
        parityrom[160]=1; parityrom[161]=0; parityrom[162]=0; parityrom[163]=1; parityrom[164]=0; parityrom[165]=1; parityrom[166]=1; parityrom[167]=0;
        parityrom[168]=0; parityrom[169]=1; parityrom[170]=1; parityrom[171]=0; parityrom[172]=1; parityrom[173]=0; parityrom[174]=0; parityrom[175]=1;
        parityrom[176]=0; parityrom[177]=1; parityrom[178]=1; parityrom[179]=0; parityrom[180]=1; parityrom[181]=0; parityrom[182]=0; parityrom[183]=1;
        parityrom[184]=1; parityrom[185]=0; parityrom[186]=0; parityrom[187]=1; parityrom[188]=0; parityrom[189]=1; parityrom[190]=1; parityrom[191]=0;
        parityrom[192]=1; parityrom[193]=0; parityrom[194]=0; parityrom[195]=1; parityrom[196]=0; parityrom[197]=1; parityrom[198]=1; parityrom[199]=0;
        parityrom[200]=0; parityrom[201]=1; parityrom[202]=1; parityrom[203]=0; parityrom[204]=1; parityrom[205]=0; parityrom[206]=0; parityrom[207]=1;
        parityrom[208]=0; parityrom[209]=1; parityrom[210]=1; parityrom[211]=0; parityrom[212]=1; parityrom[213]=0; parityrom[214]=0; parityrom[215]=1;
        parityrom[216]=1; parityrom[217]=0; parityrom[218]=0; parityrom[219]=1; parityrom[220]=0; parityrom[221]=1; parityrom[222]=1; parityrom[223]=0;
        parityrom[224]=0; parityrom[225]=1; parityrom[226]=1; parityrom[227]=0; parityrom[228]=1; parityrom[229]=0; parityrom[230]=0; parityrom[231]=1;
        parityrom[232]=1; parityrom[233]=0; parityrom[234]=0; parityrom[235]=1; parityrom[236]=0; parityrom[237]=1; parityrom[238]=1; parityrom[239]=0;
        parityrom[240]=1; parityrom[241]=0; parityrom[242]=0; parityrom[243]=1; parityrom[244]=0; parityrom[245]=1; parityrom[246]=1; parityrom[247]=0;
        parityrom[248]=0; parityrom[249]=1; parityrom[250]=1; parityrom[251]=0; parityrom[252]=1; parityrom[253]=0; parityrom[254]=0; parityrom[255]=1;
    end

    always @(posedge clk) begin
        if (ps2_clk != clk_inter) begin
            clk_inter <= ps2_clk;
            clk_count <= 4'd0;
        end
        else if (clk_count == DEBOUNCE_DELAY) begin
            ps2_clk_clean <= clk_inter;
        end
        else begin
            clk_count <= clk_count + 1'b1;
        end
    end

    always @(posedge clk) begin
        if (ps2_data != data_inter) begin
            data_inter <= ps2_data;
            data_count <= 4'd0;
        end
        else if (data_count == DEBOUNCE_DELAY) begin
            ps2_data_clean <= data_inter;
        end
        else begin
            data_count <= data_count + 1'b1;
        end
    end

    always @(posedge clk) begin
        ps2_clk_s  <= ps2_clk_clean;
        ps2_data_s <= ps2_data_clean;
    end

    assign rx_parity = parityrom[frame[8:1]];
    assign tx_parity = parityrom[tx_data];

    assign ps2_clk  = (ps2_clk_h  == 1'b1) ? 1'bz : 1'b0;
    assign ps2_data = (ps2_data_h == 1'b1) ? 1'bz : 1'b0;

    assign busy = (state == idle) ? 1'b0 : 1'b1;
    assign reset_bit_count = (state == idle) ? 1'b1 : 1'b0;
    assign shift_frame = ((state == rx_down_edge) || (state == tx_clk_l)) ? 1'b1 : 1'b0;

    always @(posedge clk) begin
        if (rst == 1'b1) begin
            state <= idle;
            ps2_clk_h <= 1'b1;
            ps2_data_h <= 1'b1;
            load_tx_data <= 1'b0;
            load_rx_data <= 1'b0;
            read_data <= 1'b0;
            err <= 1'b0;
        end
        else begin
            ps2_clk_h <= 1'b1;
            ps2_data_h <= 1'b1;
            load_tx_data <= 1'b0;
            load_rx_data <= 1'b0;
            read_data <= 1'b0;
            err <= 1'b0;

            case (state)
                idle: begin
                    if (ps2_clk_s == 1'b0)
                        state <= rx_down_edge;
                    else if (write_data == 1'b1)
                        state <= tx_force_clk_l;
                    else
                        state <= idle;
                end

                rx_clk_h: begin
                    if (bit_count == NUMBITS) begin
                        if (!(rx_parity == frame[PARITY_BIT]))
                            state <= rx_error_parity;
                        else begin
                            load_rx_data <= 1'b1;
                            state <= rx_data_ready;
                        end
                    end
                    else if (ps2_clk_s == 1'b0)
                        state <= rx_down_edge;
                    else
                        state <= rx_clk_h;
                end

                rx_down_edge: begin
                    state <= rx_clk_l;
                end

                rx_clk_l: begin
                    if (ps2_clk_s == 1'b1)
                        state <= rx_clk_h;
                    else
                        state <= rx_clk_l;
                end

                rx_error_parity: begin
                    err <= 1'b1;
                    state <= idle;
                end

                rx_data_ready: begin
                    read_data <= 1'b1;
                    state <= idle;
                end

                tx_force_clk_l: begin
                    load_tx_data <= 1'b1;
                    ps2_clk_h <= 1'b0;
                    if (delay_100us_done == 1'b1)
                        state <= tx_bring_data_down;
                    else
                        state <= tx_force_clk_l;
                end

                tx_bring_data_down: begin
                    ps2_clk_h <= 1'b0;
                    ps2_data_h <= 1'b0;
                    if (delay_20us_done == 1'b1)
                        state <= tx_release_clk;
                    else
                        state <= tx_bring_data_down;
                end

                tx_release_clk: begin
                    ps2_clk_h <= 1'b1;
                    ps2_data_h <= 1'b0;
                    state <= tx_first_wait_down_edge;
                end

                tx_first_wait_down_edge: begin
                    ps2_data_h <= 1'b0;
                    if (delay_63clk_done == 1'b1) begin
                        if (ps2_clk_s == 1'b0)
                            state <= tx_clk_l;
                        else
                            state <= tx_first_wait_down_edge;
                    end
                    else
                        state <= tx_first_wait_down_edge;
                end

                tx_clk_l: begin
                    ps2_data_h <= frame[0];
                    state <= tx_wait_up_edge;
                end

                tx_wait_up_edge: begin
                    ps2_data_h <= frame[0];
                    if (bit_count == (NUMBITS - 1)) begin
                        ps2_data_h <= 1'b1;
                        state <= tx_wait_up_edge_before_ack;
                    end
                    else if (ps2_clk_s == 1'b1)
                        state <= tx_clk_h;
                    else
                        state <= tx_wait_up_edge;
                end

                tx_clk_h: begin
                    ps2_data_h <= frame[0];
                    if (ps2_clk_s == 1'b0)
                        state <= tx_clk_l;
                    else
                        state <= tx_clk_h;
                end

                tx_wait_up_edge_before_ack: begin
                    ps2_data_h <= 1'b1;
                    if (ps2_clk_s == 1'b1)
                        state <= tx_wait_ack;
                    else
                        state <= tx_wait_up_edge_before_ack;
                end

                tx_wait_ack: begin
                    if (ps2_clk_s == 1'b0) begin
                        if (ps2_data_s == 1'b0)
                            state <= tx_received_ack;
                        else
                            state <= tx_error_no_ack;
                    end
                    else
                        state <= tx_wait_ack;
                end

                tx_received_ack: begin
                    if ((ps2_clk_s == 1'b1) && (ps2_data_s == 1'b1))
                        state <= idle;
                    else
                        state <= tx_received_ack;
                end

                tx_error_no_ack: begin
                    if ((ps2_clk_s == 1'b1) && (ps2_data_s == 1'b1)) begin
                        err <= 1'b1;
                        state <= idle;
                    end
                    else
                        state <= tx_error_no_ack;
                end

                default: begin
                    err <= 1'b1;
                    state <= idle;
                end
            endcase
        end
    end

    always @(*) begin
        delay_100us_counter_enable = (state == tx_force_clk_l) ? 1'b1 : 1'b0;
        delay_20us_counter_enable  = (state == tx_bring_data_down) ? 1'b1 : 1'b0;
        delay_63clk_counter_enable = (state == tx_first_wait_down_edge) ? 1'b1 : 1'b0;
    end

    always @(posedge clk) begin
        if (delay_100us_counter_enable == 1'b1) begin
            if (delay_100us_count == DELAY_100US) begin
                delay_100us_count <= delay_100us_count;
                delay_100us_done <= 1'b1;
            end
            else begin
                delay_100us_count <= delay_100us_count + 1'b1;
                delay_100us_done <= 1'b0;
            end
        end
        else begin
            delay_100us_count <= 14'd0;
            delay_100us_done <= 1'b0;
        end
    end

    always @(posedge clk) begin
        if (delay_20us_counter_enable == 1'b1) begin
            if (delay_20us_count == DELAY_20US) begin
                delay_20us_count <= delay_20us_count;
                delay_20us_done <= 1'b1;
            end
            else begin
                delay_20us_count <= delay_20us_count + 1'b1;
                delay_20us_done <= 1'b0;
            end
        end
        else begin
            delay_20us_count <= 11'd0;
            delay_20us_done <= 1'b0;
        end
    end

    always @(posedge clk) begin
        if (delay_63clk_counter_enable == 1'b1) begin
            if (delay_63clk_count == DELAY_63CLK) begin
                delay_63clk_count <= delay_63clk_count;
                delay_63clk_done <= 1'b1;
            end
            else begin
                delay_63clk_count <= delay_63clk_count + 1'b1;
                delay_63clk_done <= 1'b0;
            end
        end
        else begin
            delay_63clk_count <= 7'd0;
            delay_63clk_done <= 1'b0;
        end
    end

    always @(posedge clk) begin
        if (reset_bit_count == 1'b1)
            bit_count <= 4'd0;
        else if (shift_frame == 1'b1)
            bit_count <= bit_count + 1'b1;
    end

    always @(posedge clk) begin
        if (load_tx_data == 1'b1) begin
            frame[8:1] <= tx_data;
            frame[0]   <= 1'b0;
            frame[10]  <= 1'b1;
            frame[9]   <= tx_parity;
        end
        else if (shift_frame == 1'b1) begin
            frame[9:0] <= frame[10:1];
            frame[10]  <= ps2_data_s;
        end
    end

    always @(posedge clk) begin
        if (load_rx_data == 1'b1)
            rx_data <= frame[8:1];
    end

endmodule
