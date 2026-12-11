`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 11.12.2026
// Design Name: Processador RV32I
// Module Name: display_hex
// Project Name: processador_riscV
// Target Device: Artix-7 Nexys A7-100T
// Tool Version: Vivado 2025.2
// Description: Mostra um valor de 32 bits em hexadecimal nos 8 displays de 7
//              segmentos da placa, um digito por vez (varredura).
//
// Dependencies: nenhuma
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Adaptado dos modulos multiplex_display.v (varredura) e BCD_to_7segment.v
//   (tabela hexadecimal) do autor. A conversao do digito ativo e
//   combinacional, sem a FSM que convertia os 8 digitos em serie.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file display_hex.sv
 * @brief Varredura dos 8 displays de 7 segmentos mostrando um valor em hexa.
 *
 * Um contador troca o digito aceso a cada 1 ms (100 000 ciclos de 100 MHz),
 * entao a tela inteira e refeita a cada 8 ms. Em cada digito, o nibble
 * correspondente de `value_i` passa pela tabela hexadecimal (B e D em
 * minusculo para nao confundir com 8 e 0). Catodos e anodos sao ativos em
 * nivel baixo, como na Nexys A7, e o ponto decimal fica apagado. As saidas
 * sao registradas para nao gerar glitch na troca de digito.
 *
 * @param clk Clock de 100 MHz; tambem conta o tempo da varredura.
 * @param value_i Valor mostrado; o digito 7 (mais a esquerda) e `value_i[31:28]`.
 * @retval seg_o Catodos CA..CG em [6:0] e DP em [7], ativos em nivel baixo.
 * @retval an_o Anodos dos 8 digitos, ativos em nivel baixo, um aceso por vez.
 */
module display_hex (
    input  logic        clk,
    input  logic [31:0] value_i,
    output logic [7:0]  seg_o,
    output logic [7:0]  an_o
);

    localparam int TICKS_PER_DIGIT = 100_000;   // 1 ms a 100 MHz

    logic [16:0] tick_count = '0;
    logic [2:0]  digit      = '0;
    logic [3:0]  nibble;
    logic [7:0]  seg_next;

    initial begin
        seg_o = 8'hFF;
        an_o  = 8'hFF;
    end

    assign nibble = value_i[digit*4 +: 4];

    // Tabela hexadecimal ativa em nivel baixo: {DP, G, F, E, D, C, B, A}.
    always_comb begin
        case (nibble)
            4'h0: seg_next = 8'b1100_0000;
            4'h1: seg_next = 8'b1111_1001;
            4'h2: seg_next = 8'b1010_0100;
            4'h3: seg_next = 8'b1011_0000;
            4'h4: seg_next = 8'b1001_1001;
            4'h5: seg_next = 8'b1001_0010;
            4'h6: seg_next = 8'b1000_0010;
            4'h7: seg_next = 8'b1111_1000;
            4'h8: seg_next = 8'b1000_0000;
            4'h9: seg_next = 8'b1001_0000;
            4'hA: seg_next = 8'b1000_1000;
            4'hB: seg_next = 8'b1000_0011;   // b
            4'hC: seg_next = 8'b1100_0110;
            4'hD: seg_next = 8'b1010_0001;   // d
            4'hE: seg_next = 8'b1000_0110;
            default: seg_next = 8'b1000_1110; // F
        endcase
    end

    always_ff @(posedge clk) begin
        if (tick_count == TICKS_PER_DIGIT - 1) begin
            tick_count <= '0;
            digit      <= digit + 3'd1;
        end else begin
            tick_count <= tick_count + 17'd1;
        end
        an_o  <= ~(8'b0000_0001 << digit);
        seg_o <= seg_next;
    end

endmodule
