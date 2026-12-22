`timescale 1ns/1ps
module tb;
    reg clk=0, rst=1, start=0;
    reg [15:0] phase=0;
    wire [15:0] cos_out,sin_out;
    wire valid;
    `TOP dut(.clk(clk),.rst(rst),.phase(phase),.start(start),.valid(valid),
             .sin_out(sin_out),.cos_out(cos_out));
    always begin #16.666 clk=1; #16.667 clk=0; end
    integer i, fd, c, s, stride, n=0;
    reg [31:0] refdata [0:65535];
    initial begin
        if (!$value$plusargs("stride=%d",stride)) $fatal;
        fd=$fopen("build/cordic.txt","r");
        for(i=0;i<65536;i=i+1) begin
            if ($fscanf(fd,"%d %d",c,s)!=2) $fatal;
            refdata[i]={c[15:0],s[15:0]};
        end
        $fclose(fd);
        repeat (20) @(negedge clk);
        rst=0;
        // Stride zero measures a drained pipeline after a known transaction.
        if (stride==0) begin
            start=1; phase=16'h2345;
            @(negedge clk);
            start=0;
            repeat(32) @(negedge clk);
            $dumpfile("build/activity.vcd");
            $dumpvars(2,dut);
            repeat(512) begin
                @(negedge clk);
                if(valid !== 0) $fatal(1,"valid during idle");
            end
        end else for(i=0;i<544*stride;i=i+1) begin
            if(i==32*stride) begin
                $dumpfile("build/activity.vcd");
                $dumpvars(2,dut);
            end
            start=(i%stride==0 && i<544*stride);
            if(start) phase=(i/stride)*25173;
            @(negedge clk);
            if(valid !== (i>=16 && (i-16)%stride==0)) $fatal(1,"valid %d",i);
            if(valid) begin
                if({cos_out,sin_out} !== refdata[(n*25173)%65536]) $fatal(1,"value %d",n);
                n=n+1;
            end
        end
        $display("Checked %d gate-level outputs",n);
        $finish;
    end
endmodule
