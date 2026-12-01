module top(input clk, input rst_n, input [7:0] ui, output [7:0] uo_o, output [7:0] uo_a, output [7:0] uo_b,
  output [8:0] by_b, output [3:0] fc_b);
  orig_top o(.ui_in(ui),.uo_out(uo_o),.uio_in(8'd0),.uio_out(),.uio_oe(),.ena(1'b1),.clk(clk),.rst_n(rst_n));
  tt_um_trynnagetmyxboxback_tetris_attempt #(.GAME_FIX(0)) a(.ui_in(ui),.uo_out(uo_a),.uio_in(8'd0),.uio_out(),.uio_oe(),.ena(1'b1),.clk(clk),.rst_n(rst_n));
  tt_um_trynnagetmyxboxback_tetris_attempt #(.GAME_FIX(1)) b(.ui_in(ui),.uo_out(uo_b),.uio_in(8'd0),.uio_out(),.uio_oe(),.ena(1'b1),.clk(clk),.rst_n(rst_n));
  assign by_b = b.box_y; assign fc_b = b.fcol;
  wire [199:0] chain_b /*verilator public_flat_rd*/ = b.chain;
endmodule
