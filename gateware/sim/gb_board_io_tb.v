`timescale 1ns / 1ps
`default_nettype none

// gb_board_io against behavioral models of the two chains (32 bits each).
//   iverilog -g2005 -o tb.vvp gb_board_io_tb.v ../bsp/gb_board_io.v && vvp tb.vvp
module gb_board_io_tb;
    reg clk = 0, rst = 1;
    always #41.667 clk = ~clk;          // 12 MHz

    wire [15:0] sw; wire [4:0] btn; wire [3:0] key_row; wire [1:0] enc, dip; wire enc_sw;
    reg  [15:0] led = 0; reg [7:0] seg = 0; reg [3:0] digit_sel = 0, key_col = 0;
    wire sout_din, sout_sclk, sout_rclk, sin_shld, sin_sclk;
    wire sin_dout;

    gb_board_io dut (
        .clk(clk), .rst(rst),
        .sw(sw), .btn(btn), .key_row(key_row), .enc(enc), .enc_sw(enc_sw), .dip(dip),
        .led(led), .seg(seg), .digit_sel(digit_sel), .key_col(key_col),
        .sout_din(sout_din), .sout_sclk(sout_sclk), .sout_rclk(sout_rclk),
        .sin_shld(sin_shld), .sin_sclk(sin_sclk), .sin_dout(sin_dout)
    );

    // 4x595: shift on SRCLK rise (bit 0 in, toward 31), storage on RCLK rise.
    reg [31:0] sr = 0, q = 0;
    always @(posedge sout_sclk) sr <= {sr[30:0], sout_din};
    always @(posedge sout_rclk) q <= sr;

    // 4x165: parallel load while SH/LD is low; shift toward 31 on CLK rise; QH = bit 31.
    reg [31:0] d = 0, pr = 0;
    always @(posedge sin_sclk or negedge sin_shld)
        if (!sin_shld) pr <= d;
        else pr <= {pr[30:0], 1'b0};
    assign sin_dout = pr[31];

    integer errors = 0;
    task check(input [31:0] got, input [31:0] want, input [8*16-1:0] what);
        if (got !== want) begin
            errors = errors + 1;
            $display("FAIL %0s: got %h, want %h", what, got, want);
        end
    endtask

    localparam FRAME = 66 * 4 * 83.333;
    initial begin
        #200 rst = 0;
        // Pattern 1
        led = 16'hA55A; seg = 8'h3F; digit_sel = 4'b0100; key_col = 4'b0010;
        d = {16'hBEEF, 5'b10110, 4'b1001, 2'b01, 1'b1, 2'b10, 2'b00};
        #(3 * FRAME);
        check(q, {16'hA55A, ~8'h3F, ~4'b0100, 4'b0010}, "out chain");
        check({sw, btn, key_row, enc, enc_sw, dip}, d[31:2], "in chain");
        // Pattern 2: every bit flips
        led = ~led; seg = ~seg; digit_sel = ~digit_sel; key_col = ~key_col; d = ~d;
        #(3 * FRAME);
        check(q, {~16'hA55A, 8'h3F, 4'b0100, ~4'b0010}, "out chain 2");
        check({sw, btn, key_row, enc, enc_sw, dip}, d[31:2], "in chain 2");
        if (errors == 0) $display("PASS");
        else $display("FAIL (%0d)", errors);
        $finish;
    end
endmodule
