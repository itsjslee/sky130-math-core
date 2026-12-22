// Layout test vehicle. First result is valid after the second rising edge.
module alu_demo(input clk, input [31:0] a, b, input [3:0] op, output reg [31:0] y);
  reg [31:0] a_q, b_q;
  reg [3:0] op_q;
  wire [31:0] result;
  rv32_alu alu(.a(a_q), .b(b_q), .op(op_q), .y(result));
  always @(posedge clk) begin
    a_q <= a;
    b_q <= b;
    op_q <= op;
    y <= result;
  end
endmodule
