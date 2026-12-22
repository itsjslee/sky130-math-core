// Synchronous bench interface. One outstanding command. cmd=9 selects high half.
module math_core(
    input wire clk,rst,
    input wire [3:0] cmd,
    input wire [15:0] din,
    output wire [15:0] dout,
    output reg busy, valid
);
    reg [31:0] a,b,result;
    reg [1:0] engine;
    reg alu_wait;
    wire [31:0] alu_y;
    wire [15:0] ci,si,cp,sp,cg,sg;
    wire vi,vp,vg,iter_busy;
    alu_demo alu(clk,a,b,din[3:0],alu_y);
    cordic iterative(clk,rst,!busy && cmd==6,din,iter_busy,vi,ci,si);
    cordic_pipe pipeline(clk,rst,!busy && cmd==7,din,vp,cp,sp);
    cordic_gated gated(clk,rst,!busy && cmd==8,din,vg,cg,sg);
    assign dout = cmd==9 ? result[31:16] : result[15:0];

    always @(posedge clk) begin
        if (rst) begin
            a<=0; b<=0; result<=0; busy<=0; valid<=0;
            alu_wait<=0; engine<=0;
        end else if (!busy) begin
            case (cmd)
                1: a[15:0]<=din;
                2: a[31:16]<=din;
                3: b[15:0]<=din;
                4: b[31:16]<=din;
                5,6,7,8: begin
                    engine<=cmd[1:0]-2'd1;
                    busy<=1; valid<=0; alu_wait<=cmd==5;
                end
                default: ;
            endcase
        end else if (alu_wait) begin
            alu_wait<=0;
        end else if (engine==0 || (engine==1 && vi) ||
                     (engine==2 && vp) || (engine==3 && vg)) begin
            case(engine)
                0: result<=alu_y;
                1: result<={si,ci};
                2: result<={sp,cp};
                3: result<={sg,cg};
            endcase
            valid<=1; busy<=0;
        end
    end
endmodule
