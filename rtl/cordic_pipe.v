// Streaming circular CORDIC. Accept on start, consume on valid 16 edges later.
// No backpressure. Reset flushes valid bits. Data is unspecified when invalid.
module cordic_pipe #(parameter GATED = 0) (
    input wire clk, rst, start,
    input wire [15:0] phase,
    output wire valid,
    output reg signed [15:0] cos_out, sin_out
);
    reg [16:0] active;
    assign valid = active[16];
    always @(posedge clk)
        active <= rst ? 17'b0 : {active[15:0], start};

    // Valid tokens advance on the root clock even when data banks sleep.
    // Each latch-based ICG samples its enable during the low clock phase.
    wire [16:0] bank_clk;
    generate if (GATED) begin : gated
        wire [16:0] enable = {active[15:0], start};
        genvar bank;
        for (bank=0; bank<17; bank=bank+1) begin : gates
            sky130_fd_sc_hd__dlclkp_1 icg (
                .CLK(clk), .GATE(enable[bank]), .GCLK(bank_clk[bank])
            );
        end
    end else begin : ungated
        assign bank_clk = {17{clk}};
    end endgenerate

    // 20 fractional coordinate bits, phase expressed in 2^-24 turns.
    wire signed [21:0] x [0:15], y [0:15];
    wire signed [23:0] z [0:15];
    reg signed [21:0] x0, y0;
    reg signed [23:0] z0;
    assign x[0]=x0;
    assign y[0]=y0;
    assign z[0]=z0;
    always @(posedge bank_clk[0]) begin
        case (phase[15:14] + {1'b0,phase[13]})
            2'd0: begin x0 <= 636751; y0 <= 0; end
            2'd1: begin x0 <= 0; y0 <= 636751; end
            2'd2: begin x0 <= -636751; y0 <= 0; end
            default: begin x0 <= 0; y0 <= -636751; end
        endcase
        z0 <= {{2{phase[13]}},phase[13:0],8'b0};
    end

    // Rounded atan constants for stages 14 down to 0. Stage 15 only needs sign.
    localparam [359:0] ANGLES = {
        24'd163, 24'd326, 24'd652, 24'd1304, 24'd2608,
        24'd5215, 24'd10430, 24'd20860, 24'd41718, 24'd83416,
        24'd166669, 24'd332050, 24'd654136, 24'd1238021, 24'd2097152
    };
    genvar i;
    generate for (i=0; i<16; i=i+1) begin : rotate
        wire signed [21:0] dx = x[i] >>> i;
        wire signed [21:0] dy = y[i] >>> i;
        wire signed [21:0] xn = z[i][23] ? x[i]+dy : x[i]-dy;
        wire signed [21:0] yn = z[i][23] ? y[i]-dx : y[i]+dx;
        if (i<15) begin : intermediate
            reg signed [21:0] x_q, y_q;
            reg signed [23:0] z_q;
            assign x[i+1]=x_q;
            assign y[i+1]=y_q;
            assign z[i+1]=z_q;
            localparam signed [23:0] ANGLE = ANGLES[i*24 +: 24];
            always @(posedge bank_clk[i+1]) begin
                x_q <= xn;
                y_q <= yn;
                z_q <= z[i][23] ? z[i]+ANGLE : z[i]-ANGLE;
            end
        end else begin : rounded
            always @(posedge bank_clk[i+1]) begin
                cos_out <= xn[21:6] + {15'b0,xn[5]};
                sin_out <= yn[21:6] + {15'b0,yn[5]};
            end
        end
    end endgenerate
endmodule
