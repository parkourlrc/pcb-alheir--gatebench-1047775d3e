`default_nettype none

// First example: the switches on the LEDs and a hex counter on the display.
// btn[4] (C) clears the counter. The keypad's row lights the dot of the leftmost digit
// (all columns active).
module top_blink (
    input  wire clk,                    // 12 MHz from the board
    output wire sout_din, sout_sclk, sout_rclk,
    output wire sin_shld, sin_sclk,
    input  wire sin_dout
);
    reg [3:0] por = 4'd0;               // power-on reset
    always @(posedge clk) if (!por[3]) por <= por + 4'd1;
    wire rst = !por[3];

    wire [15:0] sw; wire [4:0] btn; wire [3:0] key_row; wire [1:0] enc, dip; wire enc_sw;
    reg  [7:0]  seg;
    reg  [3:0]  digit_sel;

    gb_board_io io (
        .clk(clk), .rst(rst),
        .sw(sw), .btn(btn), .key_row(key_row), .enc(enc), .enc_sw(enc_sw), .dip(dip),
        .led(sw), .seg(seg), .digit_sel(digit_sel), .key_col(4'b1111),
        .sout_din(sout_din), .sout_sclk(sout_sclk), .sout_rclk(sout_rclk),
        .sin_shld(sin_shld), .sin_sclk(sin_sclk), .sin_dout(sin_dout)
    );

    // 10 Hz counter, 1 kHz per digit.
    reg [20:0] tick = 0;
    reg [15:0] count = 0;
    always @(posedge clk)
        if (btn[4]) begin tick <= 0; count <= 0; end
        else if (tick == 21'd1_199_999) begin tick <= 0; count <= count + 16'd1; end
        else tick <= tick + 21'd1;

    reg [13:0] mux = 0;
    always @(posedge clk) mux <= mux + 14'd1;
    wire [1:0] d = mux[13:12];          // 0 = rightmost digit

    reg [3:0] nib;
    always @* begin
        nib = count[d * 4 +: 4];
        digit_sel = 4'b0001 << d;
        case (nib)                      // {dp, g..a}
            4'h0: seg = 8'h3f; 4'h1: seg = 8'h06; 4'h2: seg = 8'h5b; 4'h3: seg = 8'h4f;
            4'h4: seg = 8'h66; 4'h5: seg = 8'h6d; 4'h6: seg = 8'h7d; 4'h7: seg = 8'h07;
            4'h8: seg = 8'h7f; 4'h9: seg = 8'h6f; 4'ha: seg = 8'h77; 4'hb: seg = 8'h7c;
            4'hc: seg = 8'h39; 4'hd: seg = 8'h5e; 4'he: seg = 8'h79; default: seg = 8'h71;
        endcase
        if (d == 2'd3 && key_row != 4'd0) seg[7] = 1'b1;
    end
endmodule
