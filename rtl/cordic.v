// One turn = 65536 phase steps. Signed outputs have 14 fractional bits.
// Synchronous reset aborts a pending transaction. Sample outputs on valid.
module cordic(
    input wire clk, rst, start,
    input wire [15:0] phase,
    output reg busy, valid,
    output reg signed [15:0] cos_out, sin_out
);
    reg signed [21:0] x, y; // 20 fractional bits
    reg signed [23:0] z;
    reg [3:0] step;
    reg signed [23:0] angle;

    // atan(2^-step) in turns scaled by 2^24, rounded to nearest.
    always @* begin
        case (step)
            0: angle = 2097152;
            1: angle = 1238021;
            2: angle = 654136;
            3: angle = 332050;
            4: angle = 166669;
            5: angle = 83416;
            6: angle = 41718;
            7: angle = 20860;
            8: angle = 10430;
            9: angle = 5215;
            10: angle = 2608;
            11: angle = 1304;
            12: angle = 652;
            13: angle = 326;
            14: angle = 163;
            default: angle = 81;
        endcase
    end

    wire signed [21:0] dx = x >>> step;
    wire signed [21:0] dy = y >>> step;
    wire signed [21:0] xn = z[23] ? x + dy : x - dy;
    wire signed [21:0] yn = z[23] ? y - dx : y + dx;

    always @(posedge clk) begin
        if (rst) begin
            busy <= 0;
            valid <= 0;
            cos_out <= 0;
            sin_out <= 0;
        end else begin
            valid <= 0;
            if (busy) begin
                x <= xn;
                y <= yn;
                z <= z[23] ? z + angle : z - angle;
                step <= step + 1'b1;
                if (step == 15) begin
                    cos_out <= xn[21:6] + {15'b0,xn[5]};
                    sin_out <= yn[21:6] + {15'b0,yn[5]};
                    busy <= 0;
                    valid <= 1;
                end
            end else if (start) begin
                // Start on the nearest axis with inverse gain 0.607253.
                // Low 14 bits sign-extend to a residual in [-45,45) degrees.
                case (phase[15:14] + {1'b0,phase[13]})
                    2'd0: begin x <= 636751; y <= 0; end
                    2'd1: begin x <= 0; y <= 636751; end
                    2'd2: begin x <= -636751; y <= 0; end
                    default: begin x <= 0; y <= -636751; end
                endcase
                z <= {{2{phase[13]}},phase[13:0],8'b0};
                step <= 0;
                busy <= 1;
            end
        end
    end
endmodule
