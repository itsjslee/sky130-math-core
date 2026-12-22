`timescale 1ns/1ps
module math_core_tb;
 reg clk=0,rst=1;
 reg [3:0] cmd;
 reg [15:0] din;
 wire [15:0] dout;
 wire busy,valid;
 math_core dut(.*);
 always #5 clk=~clk;
 task send(input [3:0] op,input [15:0] data);
 begin cmd=op;din=data;@(negedge clk);end
 endtask
 task check(input integer cycles,input [31:0] want);
 integer j;
 begin
    for(j=0;j<cycles;j=j+1) begin
        if({busy,valid}!==2'b10) $fatal(1,"handshake");
        send(5,0);
    end
    if({busy,valid,dout}!=={2'b01,want[15:0]}) $fatal(1,"low %h %h",dout,want);
    send(9,0);
    if(dout!==want[31:16]) $fatal(1,"high");
 end
 endtask
 integer fd,i,c,s,k;
 initial begin
    send(0,0);rst=0;
    send(1,16'hffff);send(2,1);send(3,2);send(4,3);
    send(5,0);check(2,32'h50001);
    send(5,8);check(2,32'hfffefffd);
    send(8,1);rst=1;send(0,0);rst=0;
    if({busy,valid,dout}!==0) $fatal(1,"reset");
    fd=$fopen("build/cordic.txt","r");
    for(i=0;i<65536;i=i+1) begin
        if($fscanf(fd,"%d %d",c,s)!=2) $fatal;
        if(i%257==0 || i%8192==0)
          for(k=6;k<=8;k=k+1) begin
            send(k,i);check(17,{s[15:0],c[15:0]});
          end
    end
    $display("math_core PASS");
    $finish;
 end
endmodule
