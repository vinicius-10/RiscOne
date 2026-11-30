`timescale 1ns / 1ps
// PROTOTIPO D: decodificacao como funcoes, usadas para pre-calcular tabelas
// (colunas extras da ROM) na elaboracao. Mesma logica de imm_gen e control_unit.
package pre_pkg;
    import opcode_pkg::*;
    import func3_pkg::*;
    import func7_pkg::*;
    import alu_pkg::*;
    import branch_pkg::*;
    import mem_pkg::*;

    typedef struct packed {
        alu_op_t     alu;
        branch_op_t  br;
        logic        br_en;
        logic        a_sel;
        logic [1:0]  b_sel;
        logic        pc_write;
        logic        mem_write;
        mem_width_t  width;
        mem_signed_t sgn;
        logic        reg_write;
        logic        mem_to_reg;
    } ctrl_t;

    function automatic logic [31:0] imm_of(input logic [31:0] instruction_i);
        logic [31:0] imm_o;
        case (instruction_i[6:0])
            OPCODE_LOAD, OPCODE_OP_IMM, OPCODE_JALR:
                imm_o = {{20{instruction_i[31]}}, instruction_i[31:20]};
            OPCODE_STORE:
                imm_o = {{20{instruction_i[31]}}, instruction_i[31:25], instruction_i[11:7]};
            OPCODE_BRANCH:
                imm_o = {{19{instruction_i[31]}}, instruction_i[31], instruction_i[7],
                         instruction_i[30:25], instruction_i[11:8], 1'b0};
            OPCODE_LUI, OPCODE_AUIPC:
                imm_o = {instruction_i[31:12], 12'b0};
            OPCODE_JAL:
                imm_o = {{11{instruction_i[31]}}, instruction_i[31], instruction_i[19:12],
                         instruction_i[20], instruction_i[30:21], 1'b0};
            default:
                imm_o = {{20{instruction_i[31]}}, instruction_i[31:20]};
        endcase
        return imm_o;
    endfunction

    function automatic ctrl_t ctrl_of(input logic [31:0] instruction_i);
        ctrl_t c;
        logic [6:0] opcode;
        logic [2:0] funct3;
        logic [6:0] funct7;
        opcode = instruction_i[6:0];
        funct3 = instruction_i[14:12];
        funct7 = instruction_i[31:25];
        c.alu = OP_ADD; c.br = OP_BCT; c.br_en = 1'b0; c.a_sel = 1'b0; c.b_sel = 2'b00;
        c.pc_write = 1'b1; c.mem_write = 1'b0; c.width = MEM_WIDTH_WORD; c.sgn = MEM_UNSIGNED;
        c.reg_write = 1'b0; c.mem_to_reg = 1'b0;
        case (opcode)
            OPCODE_OP: begin
                c.reg_write = 1'b1;
                if (funct7 == F7_ZERO) begin
                    case (funct3)
                        F3_ADD:  c.alu = OP_ADD;
                        F3_SLL:  c.alu = OP_SLL;
                        F3_SLT:  c.alu = OP_SLT;
                        F3_SLTU: c.alu = OP_SLTU;
                        F3_XOR:  c.alu = OP_XOR;
                        F3_SRL:  c.alu = OP_SRL;
                        F3_OR:   c.alu = OP_OR;
                        F3_AND:  c.alu = OP_AND;
                        default: c.reg_write = 1'b0;
                    endcase
                end else if (funct7 == F7_ALT) begin
                    case (funct3)
                        F3_SUB:  c.alu = OP_SUB;
                        F3_SRA:  c.alu = OP_SRA;
                        default: c.reg_write = 1'b0;
                    endcase
                end else c.reg_write = 1'b0;
            end
            OPCODE_OP_IMM: begin
                c.reg_write = 1'b1;
                c.b_sel = 2'b01;
                case (funct3)
                    F3_ADDI:  c.alu = OP_ADD;
                    F3_SLTI:  c.alu = OP_SLT;
                    F3_SLTIU: c.alu = OP_SLTU;
                    F3_XORI:  c.alu = OP_XOR;
                    F3_ORI:   c.alu = OP_OR;
                    F3_ANDI:  c.alu = OP_AND;
                    F3_SLLI: begin
                        if (funct7 == F7_SLLI) c.alu = OP_SLL;
                        else                   c.reg_write = 1'b0;
                    end
                    F3_SRLI: begin
                        if      (funct7 == F7_SRLI) c.alu = OP_SRL;
                        else if (funct7 == F7_SRAI) c.alu = OP_SRA;
                        else                        c.reg_write = 1'b0;
                    end
                    default: c.reg_write = 1'b0;
                endcase
            end
            OPCODE_LOAD: begin
                c.alu = OP_ADD; c.b_sel = 2'b01; c.reg_write = 1'b1; c.mem_to_reg = 1'b1;
                case (funct3)
                    F3_LB:  begin c.width = MEM_WIDTH_BYTE; c.sgn = MEM_SIGNED; end
                    F3_LH:  begin c.width = MEM_WIDTH_HALF; c.sgn = MEM_SIGNED; end
                    F3_LW:  begin c.width = MEM_WIDTH_WORD; c.sgn = MEM_SIGNED; end
                    F3_LBU: begin c.width = MEM_WIDTH_BYTE; c.sgn = MEM_UNSIGNED; end
                    F3_LHU: begin c.width = MEM_WIDTH_HALF; c.sgn = MEM_UNSIGNED; end
                    default: c.reg_write = 1'b0;
                endcase
            end
            OPCODE_STORE: begin
                c.alu = OP_ADD; c.b_sel = 2'b01; c.mem_write = 1'b1;
                case (funct3)
                    F3_SB: c.width = MEM_WIDTH_BYTE;
                    F3_SH: c.width = MEM_WIDTH_HALF;
                    F3_SW: c.width = MEM_WIDTH_WORD;
                    default: c.mem_write = 1'b0;
                endcase
            end
            OPCODE_BRANCH: begin
                c.br_en = 1'b1;
                case (funct3)
                    F3_BEQ:  begin c.alu = OP_CMP;  c.br = OP_BCT; end
                    F3_BNE:  begin c.alu = OP_CMP;  c.br = OP_BCF; end
                    F3_BLT:  begin c.alu = OP_SLT;  c.br = OP_BCT; end
                    F3_BGE:  begin c.alu = OP_SLT;  c.br = OP_BCF; end
                    F3_BLTU: begin c.alu = OP_SLTU; c.br = OP_BCT; end
                    F3_BGEU: begin c.alu = OP_SLTU; c.br = OP_BCF; end
                    default: c.br_en = 1'b0;
                endcase
            end
            OPCODE_LUI: begin
                c.alu = OP_PASS_B; c.b_sel = 2'b01; c.reg_write = 1'b1;
            end
            OPCODE_AUIPC: begin
                c.alu = OP_ADD; c.a_sel = 1'b1; c.b_sel = 2'b01; c.reg_write = 1'b1;
            end
            OPCODE_JAL: begin
                c.alu = OP_PASS_B; c.b_sel = 2'b10; c.br_en = 1'b1; c.br = OP_BIP; c.reg_write = 1'b1;
            end
            OPCODE_JALR: begin
                c.br = OP_BIR;
                if (funct3 == F3_JALR) begin
                    c.alu = OP_PASS_B; c.b_sel = 2'b10; c.br_en = 1'b1; c.reg_write = 1'b1;
                end
            end
            default: ;
        endcase
        return c;
    endfunction
endpackage
