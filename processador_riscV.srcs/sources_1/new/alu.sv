`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
// 
// Create Date: 16.09.2026 09:00:49
// Design Name: Processador rv32i
// Module Name: alu
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: vivado 2025.2
// Description: Ula para realizar todos as instruções do conjunto rv32i
// 
// Dependencies: alu_pkg
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file alu.sv
 * @brief Unidade Lógica e Aritmética (ALU) do processador RV32I.
 *
 * Esta unidade executa operações aritméticas, lógicas, comparações e
 * deslocamentos sobre dois operandos de entrada. O resultado é selecionado
 * conforme o código de operação `alu_op_i` e pode ser usado diretamente pelo
 * datapath do processador.
 *
 * Operações suportadas:
 * - aritmética: soma, subtração;
 * - lógica: AND, OR, XOR;
 * - comparação: SLT, SLTU;
 * - deslocamento: SLL, SRL, SRA;
 * - passagem: PASS_B.
 *
 * A ALU não decide desvios: a condição dos branches vem do comparador dedicado
 * da `execution`. Por isso `OP_CMP` (igualdade, usado só por BEQ/BNE) não é
 * calculado aqui e cai no valor padrão 0.
 *
 * @param XLEN Largura dos operandos e do resultado da ALU. Valor padrão: 32 bits.
 * @param a_i Operando A de entrada.
 * @param b_i Operando B de entrada.
 * @param alu_op_i Código da operação a ser executada.
 * @retval alu_o Resultado da operação selecionada (0 para OP_CMP).
 */
module alu import alu_pkg::*; #(
    parameter int XLEN = 32
)(
    input  logic [XLEN-1:0] a_i,
    input  logic [XLEN-1:0] b_i,
    input  alu_op_t         alu_op_i,
    input  logic [4:0]      shamt_i,   // protótipo pB2: deslocamento direto da instrução
    output logic [XLEN-1:0] alu_o
);



    // --------------------------------------------------------
    // 1. Bloco Aritmético e Comparações (Compartilhamento CARRY4)
    // --------------------------------------------------------
    logic            is_sub;
    logic [XLEN-1:0] b_mux;
    logic [XLEN:0]   add_sub_res; 

    assign is_sub = (alu_op_i == OP_SUB)  |
                    (alu_op_i == OP_SLT)  |
                    (alu_op_i == OP_SLTU);
    
    assign b_mux  = is_sub ? ~b_i : b_i;
    assign add_sub_res = a_i + b_mux + is_sub;

    logic cmp_slt, cmp_sltu;

    assign cmp_sltu = ~add_sub_res[XLEN];
    assign cmp_slt  = (a_i[XLEN-1] != b_i[XLEN-1]) ? a_i[XLEN-1] : add_sub_res[XLEN-1];

    logic [XLEN-1:0] res_arith;
    assign res_arith = (alu_op_i == OP_SLT)  ? {{(XLEN-1){1'b0}}, cmp_slt}  :
                       (alu_op_i == OP_SLTU) ? {{(XLEN-1){1'b0}}, cmp_sltu} :
                       add_sub_res[XLEN-1:0];

    // --------------------------------------------------------
    // 2. Bloco Lógico
    // --------------------------------------------------------
    logic [XLEN-1:0] res_logic;
    always_comb begin
        case (alu_op_i)
            OP_AND:  res_logic = a_i & b_i;
            OP_OR:   res_logic = a_i | b_i;
            OP_XOR:  res_logic = a_i ^ b_i;
            default: res_logic = b_i;
        endcase
    end

    // --------------------------------------------------------
    // 3. Bloco de Deslocamento (Barrel Shifter)
    // --------------------------------------------------------
    // Protótipo pB: um só deslocador à direita. No SLL a palavra entra e sai
    // invertida (bit i <-> bit XLEN-1-i); no SRA o bit de preenchimento é a[31].
    logic [XLEN-1:0] res_shift;
    logic [XLEN-1:0] sh_in, sh_out;
    logic            sh_left, sh_fill;
    assign sh_left = (alu_op_i == OP_SLL);
    assign sh_fill = (alu_op_i == OP_SRA) & a_i[XLEN-1];
    always_comb begin
        for (int i = 0; i < XLEN; i++)
            sh_in[i] = sh_left ? a_i[XLEN-1-i] : a_i[i];
    end
    assign sh_out = XLEN'($signed({sh_fill, sh_in}) >>> shamt_i);
    always_comb begin
        for (int i = 0; i < XLEN; i++)
            res_shift[i] = sh_left ? sh_out[XLEN-1-i] : sh_out[i];
    end

    always_comb begin
        case (alu_op_i)
            OP_ADD, OP_SUB, OP_SLT, OP_SLTU:   alu_o = res_arith;
            OP_AND, OP_OR, OP_XOR, OP_PASS_B:  alu_o = res_logic;
            OP_SLL, OP_SRL, OP_SRA:            alu_o = res_shift;
            default:                           alu_o = '0;   // inclui OP_CMP
        endcase
    end

endmodule

