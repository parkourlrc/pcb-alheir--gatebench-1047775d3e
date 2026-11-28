`default_nettype none

// gb_board_io: the board's slow I/O behind the two scan chains, as parallel ports.
//
//   Output chain, 4x74HC595 (SOUT_DIN, SOUT_SCLK, SOUT_RCLK), MSB first:
//     31..16 led   15..8 seg (A..G, DP = bit 15)   7..4 digit_sel (digit 3 = bit 7)   3..0 key_col
//   Input chain, 4x74HC165 (SIN_SHLD, SIN_SCLK, SIN_DOUT), bit 31 comes out first:
//     31..16 sw   15..11 btn   10..7 key_row   6..5 enc A/B   4 enc_sw   3..2 dip   1..0 spare
//
// User side is active high: seg and digit_sel are inverted here for the common-anode display
// (segment cathodes on the 595, digit anodes through PNPs, both on at 0). key_col goes out as is;
// the rows have pull-downs, so the active column is 1.
//
// One frame: SH/LD low for one tick, 32 bits on both chains at once, then RCLK. A tick is DIV
// clocks, so SCLK = clk / (2 * DIV) and a frame takes 66 * DIV clocks (12 MHz, DIV = 4: 1.5 MHz,
// 45 kHz frames). Inputs update once per frame.
module gb_board_io #(
    parameter DIV = 4
) (
    input  wire        clk,
    input  wire        rst,
    // user side
    output reg  [15:0] sw,
    output reg  [4:0]  btn,
    output reg  [3:0]  key_row,
    output reg  [1:0]  enc,
    output reg         enc_sw,
    output reg  [1:0]  dip,
    input  wire [15:0] led,
    input  wire [7:0]  seg,
    input  wire [3:0]  digit_sel,
    input  wire [3:0]  key_col,
    // pins
    output reg         sout_din,
    output reg         sout_sclk,
    output reg         sout_rclk,
    output reg         sin_shld,
    output reg         sin_sclk,
    input  wire        sin_dout
);
    reg [7:0]  div;
    wire       tick = div == DIV - 1;
    reg [6:0]  step;                    // 0: load; 1..64: two halves per bit; 65: latch
    reg [31:0] so, si;

    always @(posedge clk)
        div <= (rst || tick) ? 8'd0 : div + 8'd1;

    always @(posedge clk)
        if (rst) begin
            step <= 7'd0;
            {sout_din, sout_sclk, sout_rclk, sin_sclk} <= 4'b0000;
            sin_shld <= 1'b1;
        end else if (tick) begin
            step <= step == 7'd65 ? 7'd0 : step + 7'd1;
            if (step == 7'd0) begin
                sout_rclk <= 1'b0;
                sin_shld  <= 1'b0;      // the 165s load while SH/LD is low
                so <= {led, ~seg, ~digit_sel, key_col};
            end else if (step == 7'd65) begin
                {sout_sclk, sin_sclk} <= 2'b00;
                sout_rclk <= 1'b1;      // 595 storage registers take the frame
                {sw, btn, key_row, enc, enc_sw, dip} <= si[31:2];
            end else if (step[0]) begin // low half: next bit out
                sin_shld <= 1'b1;
                {sout_sclk, sin_sclk} <= 2'b00;
                sout_din <= so[31];
                so <= {so[30:0], 1'b0};
            end else begin              // high half: both chains shift; sample before the edge
                {sout_sclk, sin_sclk} <= 2'b11;
                si <= {si[30:0], sin_dout};
            end
        end
endmodule
