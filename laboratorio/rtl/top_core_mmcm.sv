`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 13.12.2026 12:00:00
// Design Name: Processador RV32I
// Module Name: top_core_mmcm
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Top de laboratorio: o top_core com o clock gerado por um MMCM,
//              para rodar o core em outra frequencia (testes de medicao e
//              overclock). Fica fora do projeto principal (.xpr/synth.ps1).
//
// Dependencies: MMCME2_BASE, BUFG (UNISIM), top_core
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Gerado pelo scripts/bit_clock.ps1, que escolhe MULT_F/DIVCLK/DIV_F e os
//   passa por synth_design -generic. Portas iguais as do top_core: usa o
//   mesmo XDC; o Vivado deriva o clock de CLKOUT0 do create_clock de 10 ns.
//   Plano: docs/planos/2026-12-13-clock-mmcm-laboratorio.md.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file top_core_mmcm.sv
 * @brief top_core com clock de 100 MHz * MULT_F / (DIVCLK * DIV_F).
 *
 * O core fica em reset ate o MMCM travar (LOCKED), alem do botao CPU_RESETN.
 *
 * @param MULT_F Multiplicador do VCO (CLKFBOUT_MULT_F, passo de 0,125).
 * @param DIVCLK Divisor da entrada (DIVCLK_DIVIDE).
 * @param DIV_F Divisor da saida CLKOUT0 (CLKOUT0_DIVIDE_F, passo de 0,125).
 */
module top_core_mmcm #(
    parameter real MULT_F = 10.0,
    parameter int  DIVCLK = 1,
    parameter real DIV_F  = 10.0
) (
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

    logic clk_mmcm, clk_core, clk_fb, locked;

    MMCME2_BASE #(
        .CLKIN1_PERIOD   (10.0),
        .CLKFBOUT_MULT_F (MULT_F),
        .DIVCLK_DIVIDE   (DIVCLK),
        .CLKOUT0_DIVIDE_F(DIV_F)
    ) mmcm_inst (
        .CLKIN1   (clk),
        .CLKFBIN  (clk_fb),
        .CLKFBOUT (clk_fb),     // realimentacao interna: sem alinhamento de fase com o pino
        .CLKFBOUTB(),
        .CLKOUT0  (clk_mmcm),
        .CLKOUT0B (),
        .CLKOUT1  (), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4  (), .CLKOUT5 (), .CLKOUT6(),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (1'b0)
    );

    BUFG bufg_core (.I(clk_mmcm), .O(clk_core));

    top_core top_inst (
        .clk        (clk_core),
        .CPU_RESETN (CPU_RESETN & locked),   // reset ate o MMCM travar
        .switch     (switch),
        .BTNC       (BTNC),
        .BTNU       (BTNU),
        .BTNL       (BTNL),
        .BTNR       (BTNR),
        .BTND       (BTND),
        .led        (led),
        .c_7_segment(c_7_segment),
        .a_7_segment(a_7_segment),
        .led_rgb_1_r(led_rgb_1_r),
        .led_rgb_1_g(led_rgb_1_g),
        .JA         (JA)
    );
endmodule
