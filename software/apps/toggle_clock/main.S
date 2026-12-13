/*
 * @file main.S
 * @brief Gera no PMOD ondas quadradas com periodo exato em ciclos, para medir o clock.
 *
 * Um contador e incrementado e escrito em io_out2 (JA1..JA4 = bits 0..3) a cada
 * 500 ciclos. Como o core e monociclo (CPI = 1, inclusive em desvio tomado), o
 * bit k tem meio periodo de 500 * 2^k ciclos:
 *
 *     f(JA1) = f_clk / 1000   (100 MHz -> 100 kHz, 20 MHz -> 20 kHz, 10 MHz -> 10 kHz)
 *     f(JA2) = f_clk / 2000,  f(JA3) = f_clk / 4000,  f(JA4) = f_clk / 8000
 *
 * Os LEDs mostram o contador >> 16: o LED0 muda a cada 65536 * 500 ciclos
 * (0,33 s a 100 MHz, 3,3 s a 10 MHz), o que ja mostra a olho a troca de clock.
 * Nunca retorna. Conferido ciclo a ciclo pelo tb_toggle_clock.
 *
 * Ciclos por volta do laco: 6 instrucoes fixas + 2 por volta do atraso
 * = 6 + 2 * ATRASO = 500. Ao mudar o laco, refazer a conta e o HALF do testbench.
 */
    .equ IO_BASE, 0x40000000        # out0 = LEDs (+0), out2 = PMOD JA1..JA4 (+8)
    .equ ATRASO,  247               # 6 + 2 * 247 = 500 ciclos por escrita

    .section .text
    .globl main
main:
    li      a0, IO_BASE             # lui (parte baixa zero: 1 instrucao)
    li      s0, 0
laco:
    addi    s0, s0, 1               # 1
    sw      s0, 8(a0)               # 2: PMOD JA1..JA4 = s0[3:0]
    srli    t1, s0, 16              # 3
    sw      t1, 0(a0)               # 4: LEDs = s0 >> 16
    li      t0, ATRASO              # 5: addi (cabe em 12 bits)
atraso:
    addi    t0, t0, -1              # 2 por volta
    bnez    t0, atraso
    j       laco                    # 6
