// op = {alternate, funct3}. Decode must assert alternate only for SUB/SRA.
module rv32_alu(input [31:0] a, b, input [3:0] op, output reg [31:0] y);
  always @* begin
    case (op)
      4'h0: y = a + b;
      4'h8: y = a - b;
      4'h1: y = a << b[4:0];
      4'h2: y = {31'b0, $signed(a) < $signed(b)};
      4'h3: y = {31'b0, a < b};
      4'h4: y = a ^ b;
      4'h5: y = a >> b[4:0];
      4'hd: y = $signed(a) >>> b[4:0];
      4'h6: y = a | b;
      4'h7: y = a & b;
      default: y = 0;
    endcase
  end
endmodule
