`timescale 1ns/1ps
module cordic_pipe_tb;
    reg clk=0, rst, start;
    reg [15:0] phase;
    wire valid;
    wire signed [15:0] cos_out, sin_out;
    `ifdef TEST_GATED
    cordic_gated dut(.*);
    `else
    cordic_pipe dut(.*);
    `endif
    always #5 clk=~clk;

    reg [31:0] reference [0:65535];
    reg [15:0] pending [0:16];
    reg [16:0] expected;
    integer fd, c, s, i, j, count=0;
    task tick(input bit reset, input bit enable, input [15:0] angle);
        begin
            rst=reset; start=enable; phase=angle;
            @(negedge clk);
            for (j=16;j>0;j=j-1) pending[j]=pending[j-1];
            pending[0]=angle;
            expected=reset ? 0 : {expected[15:0],enable};
            if (valid !== expected[16]) $fatal(1,"valid mismatch at %t",$time);
            if (valid) begin
                if ({cos_out,sin_out} !== reference[pending[16]])
                    $fatal(1,"mismatch at phase %h", pending[16]);
                count=count+1;
            end
        end
    endtask
    initial begin
        fd=$fopen("build/cordic.txt","r");
        for (i=0;i<65536;i=i+1) begin
            if ($fscanf(fd,"%d %d",c,s)!=2) $fatal(1,"missing reference");
            reference[i]={c[15:0],s[15:0]};
        end
        $fclose(fd);
        tick(1,0,0);
        repeat(16) tick(0,1,$random);
        tick(1,1,0);
        // Odd stride visits every input exactly once and crosses quadrants.
        for (i=0;i<65536;i=i+1) tick(0,1,i*25173);
        repeat(17) tick(0,0,0);
        if (count!=65536) $fatal(1,"count mismatch");
        repeat(1024) tick(0,$random,$random);
        repeat(17) tick(0,0,0);
        $display("All 65536 phases match, plus %0d sparse results",count-65536);
        $finish;
    end
endmodule
