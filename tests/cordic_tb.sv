`timescale 1ns/1ps
module cordic_tb;
    reg clk=0, rst=1, start=0;
    reg [15:0] phase;
    wire busy, valid;
    wire signed [15:0] cos_out, sin_out;
    cordic dut(.*);
    always #5 clk = ~clk;
    task tick;
        begin @(negedge clk); end
    endtask
    integer p, i, fd;
    initial begin
        fd=$fopen("build/cordic.txt","w");
        if (!fd) $fatal(1,"open failed");
        tick();
        rst=0; start=1; phase=123; tick();
        if (busy !== 1) $fatal(1,"start failed");
        rst=1; tick();
        if ({busy,valid,cos_out,sin_out} !== 34'b0) $fatal(1,"reset failed");
        rst=0;
        for (p=0;p<65536;p=p+1) begin
            phase=p[15:0]; start=1; tick();
            if ({busy,valid} !== 2'b10) $fatal(1,"accept %d",p);
            phase=~phase;
            for (i=1;i<=16;i=i+1) begin
                start=(i==4 || i==16);
                tick();
                if ({busy,valid} !== ((i==16)?2'b01:2'b10)) $fatal(1,"latency");
            end
            $fdisplay(fd,"%0d %0d",cos_out,sin_out);
        end
        start=0; tick();
        if ({busy,valid} !== 0) $fatal(1,"idle");
        $fclose(fd);
        $finish;
    end
endmodule
