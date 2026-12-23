module MouseDisplay(
    input  wire        pixel_clk,
    input  wire [11:0] xpos,
    input  wire [11:0] ypos,
    input  wire [11:0] hcount,
    input  wire [11:0] vcount,
    output wire        enable_mouse_display_out,
    output reg  [3:0]  red_out,
    output reg  [3:0]  green_out,
    output reg  [3:0]  blue_out
);

    reg [1:0] mouserom [0:255];

    reg [1:0] mousepixel;
    reg       enable_mouse_display;
    reg [3:0] xdiff;
    reg [3:0] ydiff;

    wire [11:0] x_diff_temp;
    wire [11:0] y_diff_temp;

    initial begin
        mouserom[0]   = 2'b00; mouserom[1]   = 2'b00; mouserom[2]   = 2'b11; mouserom[3]   = 2'b11;
        mouserom[4]   = 2'b11; mouserom[5]   = 2'b11; mouserom[6]   = 2'b11; mouserom[7]   = 2'b11;
        mouserom[8]   = 2'b11; mouserom[9]   = 2'b11; mouserom[10]  = 2'b11; mouserom[11]  = 2'b11;
        mouserom[12]  = 2'b11; mouserom[13]  = 2'b11; mouserom[14]  = 2'b11; mouserom[15]  = 2'b11;
        mouserom[16]  = 2'b00; mouserom[17]  = 2'b01; mouserom[18]  = 2'b00; mouserom[19]  = 2'b11;
        mouserom[20]  = 2'b11; mouserom[21]  = 2'b11; mouserom[22]  = 2'b11; mouserom[23]  = 2'b11;
        mouserom[24]  = 2'b11; mouserom[25]  = 2'b11; mouserom[26]  = 2'b11; mouserom[27]  = 2'b11;
        mouserom[28]  = 2'b11; mouserom[29]  = 2'b11; mouserom[30]  = 2'b11; mouserom[31]  = 2'b11;
        mouserom[32]  = 2'b00; mouserom[33]  = 2'b01; mouserom[34]  = 2'b01; mouserom[35]  = 2'b00;
        mouserom[36]  = 2'b11; mouserom[37]  = 2'b11; mouserom[38]  = 2'b11; mouserom[39]  = 2'b11;
        mouserom[40]  = 2'b11; mouserom[41]  = 2'b11; mouserom[42]  = 2'b11; mouserom[43]  = 2'b11;
        mouserom[44]  = 2'b11; mouserom[45]  = 2'b11; mouserom[46]  = 2'b11; mouserom[47]  = 2'b11;
        mouserom[48]  = 2'b00; mouserom[49]  = 2'b01; mouserom[50]  = 2'b01; mouserom[51]  = 2'b01;
        mouserom[52]  = 2'b00; mouserom[53]  = 2'b11; mouserom[54]  = 2'b11; mouserom[55]  = 2'b11;
        mouserom[56]  = 2'b11; mouserom[57]  = 2'b11; mouserom[58]  = 2'b11; mouserom[59]  = 2'b11;
        mouserom[60]  = 2'b11; mouserom[61]  = 2'b11; mouserom[62]  = 2'b11; mouserom[63]  = 2'b11;
        mouserom[64]  = 2'b00; mouserom[65]  = 2'b01; mouserom[66]  = 2'b01; mouserom[67]  = 2'b01;
        mouserom[68]  = 2'b01; mouserom[69]  = 2'b00; mouserom[70]  = 2'b11; mouserom[71]  = 2'b11;
        mouserom[72]  = 2'b11; mouserom[73]  = 2'b11; mouserom[74]  = 2'b11; mouserom[75]  = 2'b11;
        mouserom[76]  = 2'b11; mouserom[77]  = 2'b11; mouserom[78]  = 2'b11; mouserom[79]  = 2'b11;
        mouserom[80]  = 2'b00; mouserom[81]  = 2'b01; mouserom[82]  = 2'b01; mouserom[83]  = 2'b01;
        mouserom[84]  = 2'b01; mouserom[85]  = 2'b01; mouserom[86]  = 2'b00; mouserom[87]  = 2'b11;
        mouserom[88]  = 2'b11; mouserom[89]  = 2'b11; mouserom[90]  = 2'b11; mouserom[91]  = 2'b11;
        mouserom[92]  = 2'b11; mouserom[93]  = 2'b11; mouserom[94]  = 2'b11; mouserom[95]  = 2'b11;
        mouserom[96]  = 2'b00; mouserom[97]  = 2'b01; mouserom[98]  = 2'b01; mouserom[99]  = 2'b01;
        mouserom[100] = 2'b01; mouserom[101] = 2'b01; mouserom[102] = 2'b01; mouserom[103] = 2'b00;
        mouserom[104] = 2'b11; mouserom[105] = 2'b11; mouserom[106] = 2'b11; mouserom[107] = 2'b11;
        mouserom[108] = 2'b11; mouserom[109] = 2'b11; mouserom[110] = 2'b11; mouserom[111] = 2'b11;
        mouserom[112] = 2'b00; mouserom[113] = 2'b01; mouserom[114] = 2'b01; mouserom[115] = 2'b01;
        mouserom[116] = 2'b01; mouserom[117] = 2'b01; mouserom[118] = 2'b01; mouserom[119] = 2'b01;
        mouserom[120] = 2'b00; mouserom[121] = 2'b11; mouserom[122] = 2'b11; mouserom[123] = 2'b11;
        mouserom[124] = 2'b11; mouserom[125] = 2'b11; mouserom[126] = 2'b11; mouserom[127] = 2'b11;
        mouserom[128] = 2'b00; mouserom[129] = 2'b01; mouserom[130] = 2'b01; mouserom[131] = 2'b01;
        mouserom[132] = 2'b01; mouserom[133] = 2'b01; mouserom[134] = 2'b00; mouserom[135] = 2'b00;
        mouserom[136] = 2'b00; mouserom[137] = 2'b00; mouserom[138] = 2'b11; mouserom[139] = 2'b11;
        mouserom[140] = 2'b11; mouserom[141] = 2'b11; mouserom[142] = 2'b11; mouserom[143] = 2'b11;
        mouserom[144] = 2'b00; mouserom[145] = 2'b01; mouserom[146] = 2'b01; mouserom[147] = 2'b01;
        mouserom[148] = 2'b01; mouserom[149] = 2'b01; mouserom[150] = 2'b00; mouserom[151] = 2'b11;
        mouserom[152] = 2'b11; mouserom[153] = 2'b11; mouserom[154] = 2'b11; mouserom[155] = 2'b11;
        mouserom[156] = 2'b11; mouserom[157] = 2'b11; mouserom[158] = 2'b11; mouserom[159] = 2'b11;
        mouserom[160] = 2'b00; mouserom[161] = 2'b01; mouserom[162] = 2'b00; mouserom[163] = 2'b00;
        mouserom[164] = 2'b01; mouserom[165] = 2'b01; mouserom[166] = 2'b00; mouserom[167] = 2'b11;
        mouserom[168] = 2'b11; mouserom[169] = 2'b11; mouserom[170] = 2'b11; mouserom[171] = 2'b11;
        mouserom[172] = 2'b11; mouserom[173] = 2'b11; mouserom[174] = 2'b11; mouserom[175] = 2'b11;
        mouserom[176] = 2'b00; mouserom[177] = 2'b00; mouserom[178] = 2'b11; mouserom[179] = 2'b11;
        mouserom[180] = 2'b00; mouserom[181] = 2'b01; mouserom[182] = 2'b01; mouserom[183] = 2'b00;
        mouserom[184] = 2'b11; mouserom[185] = 2'b11; mouserom[186] = 2'b11; mouserom[187] = 2'b11;
        mouserom[188] = 2'b11; mouserom[189] = 2'b11; mouserom[190] = 2'b11; mouserom[191] = 2'b11;
        mouserom[192] = 2'b00; mouserom[193] = 2'b11; mouserom[194] = 2'b11; mouserom[195] = 2'b11;
        mouserom[196] = 2'b00; mouserom[197] = 2'b01; mouserom[198] = 2'b01; mouserom[199] = 2'b00;
        mouserom[200] = 2'b11; mouserom[201] = 2'b11; mouserom[202] = 2'b11; mouserom[203] = 2'b11;
        mouserom[204] = 2'b11; mouserom[205] = 2'b11; mouserom[206] = 2'b11; mouserom[207] = 2'b11;
        mouserom[208] = 2'b11; mouserom[209] = 2'b11; mouserom[210] = 2'b11; mouserom[211] = 2'b11;
        mouserom[212] = 2'b11; mouserom[213] = 2'b00; mouserom[214] = 2'b01; mouserom[215] = 2'b01;
        mouserom[216] = 2'b00; mouserom[217] = 2'b11; mouserom[218] = 2'b11; mouserom[219] = 2'b11;
        mouserom[220] = 2'b11; mouserom[221] = 2'b11; mouserom[222] = 2'b11; mouserom[223] = 2'b11;
        mouserom[224] = 2'b11; mouserom[225] = 2'b11; mouserom[226] = 2'b11; mouserom[227] = 2'b11;
        mouserom[228] = 2'b11; mouserom[229] = 2'b00; mouserom[230] = 2'b01; mouserom[231] = 2'b01;
        mouserom[232] = 2'b00; mouserom[233] = 2'b11; mouserom[234] = 2'b11; mouserom[235] = 2'b11;
        mouserom[236] = 2'b11; mouserom[237] = 2'b11; mouserom[238] = 2'b11; mouserom[239] = 2'b11;
        mouserom[240] = 2'b11; mouserom[241] = 2'b11; mouserom[242] = 2'b11; mouserom[243] = 2'b11;
        mouserom[244] = 2'b11; mouserom[245] = 2'b11; mouserom[246] = 2'b00; mouserom[247] = 2'b00;
        mouserom[248] = 2'b11; mouserom[249] = 2'b11; mouserom[250] = 2'b11; mouserom[251] = 2'b11;
        mouserom[252] = 2'b11; mouserom[253] = 2'b11; mouserom[254] = 2'b11; mouserom[255] = 2'b11;

        mousepixel = 2'b00;
        enable_mouse_display = 1'b0;
        xdiff = 4'd0;
        ydiff = 4'd0;
        red_out = 4'h0;
        green_out = 4'h0;
        blue_out = 4'h0;
    end

    assign x_diff_temp = hcount - xpos;
    assign y_diff_temp = vcount - ypos;

    always @(*) begin
        xdiff = x_diff_temp[3:0];
        ydiff = y_diff_temp[3:0];
    end

    always @(posedge pixel_clk) begin
        mousepixel <= mouserom[{ydiff, xdiff}];
    end

    always @(posedge pixel_clk) begin
        if ((hcount >= (xpos + 12'h001)) && (hcount < (xpos + 12'd16 - 12'h001)) &&
            (vcount >= ypos) && (vcount < (ypos + 12'd16)) &&
            ((mousepixel == 2'b00) || (mousepixel == 2'b01)))
            enable_mouse_display <= 1'b1;
        else
            enable_mouse_display <= 1'b0;
    end

    assign enable_mouse_display_out = enable_mouse_display;

    always @(posedge pixel_clk) begin
        if (enable_mouse_display == 1'b1) begin
            if (mousepixel == 2'b01) begin
                red_out   <= 4'hF;
                green_out <= 4'hF;
                blue_out  <= 4'hF;
            end
            else if (mousepixel == 2'b00) begin
                red_out   <= 4'h0;
                green_out <= 4'h0;
                blue_out  <= 4'h0;
            end
        end
    end

endmodule
