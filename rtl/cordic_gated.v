// SKY130 streaming implementation. Same protocol as cordic_pipe.
module cordic_gated(
    input wire clk, rst, start,
    input wire [15:0] phase,
    output wire valid,
    output wire signed [15:0] cos_out, sin_out
);
    cordic_pipe #(.GATED(1)) core(
        .clk(clk), .rst(rst), .start(start), .phase(phase),
        .valid(valid), .cos_out(cos_out), .sin_out(sin_out)
    );
endmodule
