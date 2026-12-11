`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 27.10.2026 16:54:24
// Design Name: 
// Module Name: top_core
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: core, display_hex
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Com o nucleo parado por ECALL/EBREAK, o LED16 acende (verde = ECALL,
//   vermelho = EBREAK) e o display de 7 segmentos passa a mostrar o PC da
//   instrucao em hexa; rodando, o display segue o software (io_out1).
//////////////////////////////////////////////////////////////////////////////////


module top_core (
    input  logic        clk,
    input  logic        CPU_RESETN,
    input  logic [15:0] switch,
    input  logic        BTNC,
    input  logic        BTNU,
    input  logic        BTNL,
    input  logic        BTNR,
    input  logic        BTND,
    output logic [15:0] led,
    output logic [7:0]  c_7_segment,
    output logic [7:0]  a_7_segment,
    output logic        led_rgb_1_r,
    output logic        led_rgb_1_g,
    inout  wire  [10:1] JA
);

    logic [3:0]  pmod_row;
    logic [31:0] io_out0, io_out1, io_out2;
    logic        halt, halt_ebreak;
    logic [31:0] halt_pc;
    logic [7:0]  pc_segment, pc_anode;

    // Entradas genericas do core (lidas em 0x4000_0010 + 4k):
    //   in0 = chaves, in1 = {BTND, BTNR, BTNL, BTNU, BTNC}, in2 = linhas PMOD, in3 livre.
    // Saidas genericas (escritas em 0x4000_0000 + 4k):
    //   out0 = LEDs, out1 = 7 seg ([7:0] catodos, [15:8] anodos), out2 = colunas PMOD, out3 livre.

    // JA[1:4] dirigem as colunas; JA[7:10] recebem as linhas do teclado.
    assign JA[4:1]  = io_out2[3:0];
    assign JA[10:7] = 4'bzzzz;
    assign pmod_row = JA[10:7];

    assign led         = io_out0[15:0];
    // Parado: display mostra o PC da ECALL/EBREAK; rodando: segue o software.
    assign c_7_segment = halt ? pc_segment : io_out1[7:0];
    assign a_7_segment = halt ? pc_anode   : io_out1[15:8];

    // LED16 apagado com o nucleo rodando; verde = ECALL, vermelho = EBREAK.
    assign led_rgb_1_g = halt & ~halt_ebreak;
    assign led_rgb_1_r = halt &  halt_ebreak;

    logic reset;
    // CPU_RESETN e ativo em nivel baixo; core espera reset ativo em nivel alto.
    assign reset = ~CPU_RESETN;

    core core_inst (
        .clk         (clk),
        .reset_i     (reset),
        .io_in0_i    ({16'b0, switch}),
        .io_in1_i    ({27'b0, BTND, BTNR, BTNL, BTNU, BTNC}),
        .io_in2_i    ({28'b0, pmod_row}),
        .io_in3_i    (32'b0),
        .io_out0_o   (io_out0),
        .io_out1_o   (io_out1),
        .io_out2_o   (io_out2),
        .io_out3_o   (),
        .halt_o      (halt),
        .halt_ebreak_o(halt_ebreak),
        .halt_pc_o   (halt_pc)
    );

    display_hex display_pc (
        .clk    (clk),
        .value_i(halt_pc),
        .seg_o  (pc_segment),
        .an_o   (pc_anode)
    );
endmodule
