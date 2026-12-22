// Small RV32I demonstration SoC. 256-byte program and data memories.
// Data RAM: 0x1000–0x10ff. Math peripheral: 0x2000 command/status,
// 0x2004 result low, 0x2008 result high. Store command as {12'b0,cmd[3:0],din[15:0]}.
// Program words are written through prog_we while reset is asserted.
module math_soc (
    input wire clk, rst,
    input wire prog_we,
    input wire [5:0] prog_addr,
    input wire [31:0] prog_data,
    output reg [31:0] pc,
    output reg halted,
    output wire math_busy, math_valid,
    output wire [15:0] math_low, math_high
);
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    reg [31:0] regs [0:31];
    integer i;
    initial begin
        for (i=0;i<64;i=i+1) begin imem[i]=32'h00100073; dmem[i]=0; end
        for (i=0;i<32;i=i+1) regs[i]=0;
    end
    wire [31:0] insn = pc[31:8] == 0 ? imem[pc[7:2]] : 32'h00100073;
    wire [6:0] opcode = insn[6:0];
    wire [4:0] rd = insn[11:7], rs1 = insn[19:15], rs2 = insn[24:20];
    wire [2:0] funct3 = insn[14:12];
    wire [6:0] funct7 = insn[31:25];
    wire [31:0] a = rs1==0 ? 0 : regs[rs1];
    wire [31:0] b = rs2==0 ? 0 : regs[rs2];
    wire [31:0] imm_i = {{20{insn[31]}},insn[31:20]};
    wire [31:0] imm_s = {{20{insn[31]}},insn[31:25],insn[11:7]};
    wire [31:0] imm_b = {{19{insn[31]}},insn[31],insn[7],insn[30:25],insn[11:8],1'b0};
    wire [31:0] imm_j = {{11{insn[31]}},insn[31],insn[19:12],insn[20],insn[30:21],1'b0};
    wire [31:0] addr = a + ((opcode==7'h23) ? imm_s : imm_i);
    wire math_write = !rst && !halted && opcode==7'h23 && funct3==3'b010 && addr==32'h2000;
    wire [3:0] math_cmd = math_write ? b[19:16] :
                          (!rst && !halted && opcode==7'h03 && addr==32'h2008) ? 4'd9 : 4'd0;
    wire [15:0] math_din = b[15:0];
    wire [15:0] math_dout;
    math_core peripheral(.clk(clk),.rst(rst),.cmd(math_cmd),.din(math_din),.dout(math_dout),.busy(math_busy),.valid(math_valid));
    assign math_low = math_dout;
    // High read selects cmd=9 during the MMIO load instruction.
    assign math_high = math_dout;
    reg [31:0] next_pc, write_data;
    reg write_rd, do_store, do_halt;
    reg [31:0] shifted;
    reg [31:0] loaded;
    reg branch_taken;
    always @* begin
        next_pc=pc+4; write_data=0; write_rd=0; do_store=0; do_halt=0;
        shifted=0; loaded=0; branch_taken=0;
        case (opcode)
            7'h37: begin write_rd=1; write_data={insn[31:12],12'b0}; end // LUI
            7'h17: begin write_rd=1; write_data=pc+{insn[31:12],12'b0}; end // AUIPC
            7'h6f: begin write_rd=1; write_data=pc+4; next_pc=pc+imm_j; end
            7'h67: if (funct3==0) begin write_rd=1; write_data=pc+4; next_pc=(a+imm_i)&32'hfffffffe; end
            7'h63: begin
                case (funct3)
                    0: branch_taken=a==b;
                    1: branch_taken=a!=b;
                    4: branch_taken=$signed(a)<$signed(b);
                    5: branch_taken=$signed(a)>=$signed(b);
                    6: branch_taken=a<b;
                    7: branch_taken=a>=b;
                    default: branch_taken=0;
                endcase
                if (branch_taken) next_pc=pc+imm_b;
            end
            7'h13,7'h33: begin // OP-IMM and OP
                write_rd=1;
                case (funct3)
                    0: write_data=opcode==7'h33 && funct7==7'h20 ? a-b : a+(opcode==7'h33 ? b : imm_i);
                    1: write_data=a << insn[24:20];
                    2: write_data=$signed(a)<$signed(opcode==7'h33 ? b : imm_i);
                    3: write_data=a<(opcode==7'h33 ? b : imm_i);
                    4: write_data=a^(opcode==7'h33 ? b : imm_i);
                    5: write_data=insn[30] ? $signed(a) >>> insn[24:20] : a >> insn[24:20];
                    6: write_data=a|(opcode==7'h33 ? b : imm_i);
                    7: write_data=a&(opcode==7'h33 ? b : imm_i);
                endcase
                if (opcode==7'h33 && (funct3==1 || funct3==5))
                    write_data=funct3==1 ? a << b[4:0] : funct7==7'h20 ? $signed(a) >>> b[4:0] : a >> b[4:0];
            end
            7'h03: begin // Loads
                write_rd=1;
                if (addr==32'h2000) loaded={30'd0,math_valid,math_busy};
                else if (addr==32'h2004 || addr==32'h2008) loaded={16'd0,math_dout};
                else if (addr[31:8]==24'h000010) loaded=dmem[addr[7:2]];
                case(funct3)
                    0: write_data={{24{loaded[8*addr[1:0]+7]}},loaded[8*addr[1:0] +: 8]};
                    1: write_data={{16{loaded[16*addr[1]+15]}},loaded[16*addr[1] +: 16]};
                    2: write_data=loaded;
                    4: write_data=(loaded >> (8*addr[1:0])) & 32'hff;
                    5: write_data=(loaded >> (16*addr[1])) & 32'hffff;
                    default: begin write_rd=0; write_data=0; end
                endcase
            end
            7'h23: if (addr[31:8]==24'h000010) do_store=1;
            7'h73: if (insn==32'h00100073) do_halt=1; // EBREAK
            7'h0f: ; // FENCE is a no-op in this single clock system
            default: do_halt=1;
        endcase
    end
    always @(posedge clk) begin
        if (prog_we) imem[prog_addr] <= prog_data;
        if (rst) begin pc<=0; halted<=0; end
        else if (!halted) begin
            pc<=next_pc;
            if (write_rd && rd!=0) regs[rd]<=write_data;
            if (do_store) begin
                case (funct3)
                    0: dmem[addr[7:2]][8*addr[1:0] +: 8]<=b[7:0];
                    1: dmem[addr[7:2]][16*addr[1] +: 16]<=b[15:0];
                    2: dmem[addr[7:2]]<=b;
                endcase
            end
            if (do_halt) halted<=1;
        end
    end
endmodule
