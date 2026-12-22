`timescale 1ns/1ps
module alu_demo_tb;
  reg clk = 0;
  reg [31:0] a, b;
  reg [3:0] op;
  wire [31:0] y, reference;
  reg [31:0] prev;
  integer i;
  alu_demo dut(clk,a,b,op,y);
  rv32_alu model(a,b,op,reference);
  initial begin
    $dumpfile("build/alu_demo.vcd");
    $dumpvars(0,alu_demo_tb);
    for (i=0; i<=1000; i=i+1) begin
      a=$random; b=$random; op=i%16;
      #5 clk=1;
      #1 if (i>0 && y !== prev) $fatal(1,"Latency mismatch at %d",i);
      prev=reference;
      #4 clk=0;
    end
    $display("1000 pipeline checks passed");
    $finish;
  end
endmodule
