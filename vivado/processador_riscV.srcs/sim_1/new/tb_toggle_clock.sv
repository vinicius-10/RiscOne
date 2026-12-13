`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 13.12.2026 12:00:00
// Design Name: Processador RV32I
// Module Name: tb_toggle_clock
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Confere, ciclo a ciclo, o periodo das ondas que o programa
//              toggle_clock gera no PMOD (medicao do clock no laboratorio).
//
// Dependencies: core e todos os seus submodulos e pacotes
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Usa os arquivos program_bytes.mem e data.mem do diretorio de execucao; o
//   scripts/run_tb.ps1 copia os de software/build/toggle_clock/.
//   Plano: docs/planos/2026-12-13-clock-mmcm-laboratorio.md.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file tb_toggle_clock.sv
 * @brief Verifica que JA1..JA4 (io_out2[3:0]) mudam a cada 500/1000/2000/4000 ciclos.
 *
 * O toggle_clock incrementa um contador e o escreve em io_out2 a cada 500
 * ciclos, entao o bit k do pino tem meio periodo de 500 * 2^k ciclos e
 * f_pino(JA1) = f_clk / 1000. O testbench conta os ciclos entre bordas
 * consecutivas de cada bit (ignorando a primeira borda, que depende da partida)
 * e exige o valor exato em todas. Falha em instrucao indefinida (X), em halt ou
 * se faltarem bordas ate o limite de ciclos.
 *
 * @param HALF Meio periodo esperado de JA1, em ciclos.
 * @param N_EDGES Bordas conferidas em JA4 (o bit mais lento).
 */
module tb_toggle_clock;

    localparam int HALF    = 500;
    localparam int N_EDGES = 4;
    localparam int MAX_CYCLES = HALF * 8 * (N_EDGES + 2);

    logic        clk;
    logic        reset;
    logic [31:0] io_out0_o, io_out1_o, io_out2_o, io_out3_o;
    logic        halt, halt_ebreak;
    logic [31:0] halt_pc;

    core dut (
        .clk        (clk),
        .reset_i    (reset),
        .io_in0_i   (32'b0),
        .io_in1_i   (32'b0),
        .io_in2_i   (32'b0),
        .io_in3_i   (32'b0),
        .io_out0_o  (io_out0_o),
        .io_out1_o  (io_out1_o),
        .io_out2_o  (io_out2_o),
        .io_out3_o  (io_out3_o),
        .halt_o        (halt),
        .halt_ebreak_o (halt_ebreak),
        .halt_pc_o     (halt_pc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;   // 100 MHz

    int         cycles, errors;
    int         last_edge [4];   // ciclo da ultima borda de cada bit (-1 = nenhuma)
    int         n_checked [4];   // intervalos conferidos por bit
    logic [3:0] prev;

    initial begin
        reset = 1'b1;
        repeat (3) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        $display("==============================================================");
        $display(" tb_toggle_clock: meio periodo de JA1..JA4 = %0d * 2^k ciclos", HALF);
        $display("==============================================================");

        errors = 0;
        for (int k = 0; k < 4; k++) begin last_edge[k] = -1; n_checked[k] = 0; end
        prev   = io_out2_o[3:0];
        cycles = 0;
        while (n_checked[3] < N_EDGES) begin
            @(negedge clk);
            cycles++;
            if ($isunknown(dut.instruction)) begin
                $display("[FAIL] instrucao indefinida em PC = 0x%08h apos %0d ciclos", dut.pc, cycles);
                errors++;
                break;
            end
            if (halt) begin
                $display("[FAIL] o programa parou (halt) em PC = 0x%08h", halt_pc);
                errors++;
                break;
            end
            if (cycles >= MAX_CYCLES) begin
                $display("[FAIL] timeout: %0d ciclos sem bordas suficientes em JA4 (%0d de %0d)",
                         cycles, n_checked[3], N_EDGES);
                errors++;
                break;
            end
            for (int k = 0; k < 4; k++) begin
                if (io_out2_o[k] !== prev[k]) begin
                    if (last_edge[k] >= 0) begin
                        if (cycles - last_edge[k] != (HALF << k)) begin
                            $display("[FAIL] JA%0d: %0d ciclos entre bordas (esperado %0d), ciclo %0d",
                                     k + 1, cycles - last_edge[k], HALF << k, cycles);
                            errors++;
                        end
                        n_checked[k]++;
                    end
                    last_edge[k] = cycles;
                end
            end
            prev = io_out2_o[3:0];
        end

        for (int k = 0; k < 4; k++)
            $display(" JA%0d: %0d intervalos conferidos de %0d ciclos", k + 1, n_checked[k], HALF << k);
        if (errors == 0) begin
            $display("[PASS] f(JA1) = f_clk / %0d", 2 * HALF);
            $display("STATUS: SUCCESS");
        end else begin
            $display(" %0d erro(s)", errors);
            $display("STATUS: FAILED");
        end
        $finish;
    end

endmodule
