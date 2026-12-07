`timescale 1ns / 1ps

module control_unit (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg        reg_write,
    output reg        mem_read,
    output reg        mem_write,
    output reg        branch,
    output reg        jump,
    output reg        jalr,
    output reg        alu_src_a_pc,
    output reg        alu_src_b_imm,
    output reg  [1:0] wb_sel,
    output reg  [2:0] imm_sel,
    output reg  [3:0] alu_ctrl,
    output reg        illegal_instr
);
    localparam OP_LUI = 7'b0110111, OP_AUIPC = 7'b0010111, OP_JAL = 7'b1101111, OP_JALR = 7'b1100111;
    localparam OP_BRANCH = 7'b1100011, OP_LOAD = 7'b0000011, OP_STORE = 7'b0100011, OP_IMM = 7'b0010011, OP_REG = 7'b0110011;
    localparam IMM_I = 3'b000, IMM_S = 3'b001, IMM_B = 3'b010, IMM_U = 3'b011, IMM_J = 3'b100;
    localparam ALU_ADD = 4'b0000, ALU_SUB = 4'b0001, ALU_SLL = 4'b0010, ALU_SLT = 4'b0011, ALU_SLTU = 4'b0100;
    localparam ALU_XOR = 4'b0101, ALU_SRL = 4'b0110, ALU_SRA = 4'b0111, ALU_OR = 4'b1000, ALU_AND = 4'b1001;

    always @(*) begin
        reg_write = 0; mem_read = 0; mem_write = 0; branch = 0; jump = 0; jalr = 0;
        alu_src_a_pc = 0; alu_src_b_imm = 0; wb_sel = 2'b00; imm_sel = IMM_I; alu_ctrl = ALU_ADD; illegal_instr = 0;

        case (opcode)
            OP_LUI:   begin reg_write = 1; wb_sel = 2'b11; imm_sel = IMM_U; end
            OP_AUIPC: begin reg_write = 1; alu_src_a_pc = 1; alu_src_b_imm = 1; imm_sel = IMM_U; end
            OP_JAL:   begin reg_write = 1; jump = 1; wb_sel = 2'b10; imm_sel = IMM_J; end
            OP_JALR:  begin reg_write = 1; jump = 1; jalr = 1; alu_src_b_imm = 1; wb_sel = 2'b10; end
            OP_BRANCH: begin
                branch = 1; imm_sel = IMM_B;
                case (funct3)
                    3'b000, 3'b001: alu_ctrl = ALU_SUB;
                    3'b100, 3'b101: alu_ctrl = ALU_SLT;
                    3'b110, 3'b111: alu_ctrl = ALU_SLTU;
                    default: illegal_instr = 1;
                endcase
            end
            OP_LOAD:  begin reg_write = 1; mem_read = 1; alu_src_b_imm = 1; wb_sel = 2'b01; end
            OP_STORE: begin mem_write = 1; alu_src_b_imm = 1; imm_sel = IMM_S; end
            OP_IMM: begin
                reg_write = 1; alu_src_b_imm = 1;
                case (funct3)
                    3'b000: alu_ctrl = ALU_ADD;  3'b010: alu_ctrl = ALU_SLT;  3'b011: alu_ctrl = ALU_SLTU;
                    3'b100: alu_ctrl = ALU_XOR;  3'b110: alu_ctrl = ALU_OR;   3'b111: alu_ctrl = ALU_AND;
                    3'b001: alu_ctrl = ALU_SLL;  3'b101: alu_ctrl = funct7[5] ? ALU_SRA : ALU_SRL;
                    default: illegal_instr = 1;
                endcase
            end
            OP_REG: begin
                reg_write = 1;
                case (funct3)
                    3'b000: alu_ctrl = funct7[5] ? ALU_SUB : ALU_ADD;
                    3'b001: alu_ctrl = ALU_SLL;  3'b010: alu_ctrl = ALU_SLT;  3'b011: alu_ctrl = ALU_SLTU;
                    3'b100: alu_ctrl = ALU_XOR;  3'b101: alu_ctrl = funct7[5] ? ALU_SRA : ALU_SRL;
                    3'b110: alu_ctrl = ALU_OR;   3'b111: alu_ctrl = ALU_AND;
                    default: illegal_instr = 1;
                endcase
            end
            default: illegal_instr = 1;
        endcase
    end
endmodule
