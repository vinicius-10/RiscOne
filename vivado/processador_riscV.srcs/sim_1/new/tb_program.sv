`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 31.10.2026 12:00:00
// Design Name: Processador RV32I
// Module Name: tb_program
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Executa no core um programa compilado com o riscv-gcc
//              (scripts/build_sw.ps1) e confere o valor de retorno de main().
//
// Dependencies: core e todos os seus submodulos e pacotes
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Usa os arquivos program_bytes.mem e data.mem do diretorio de execucao.
//   O scripts/run_tb.ps1 copia os de build/sw/selftest/ (gerando-os se preciso).
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file tb_program.sv
 * @brief Roda um programa C ate ele parar em `_halt` e verifica a0 == 0.
 *
 * Convencao do software/common/crt0.S: main() retorna 0 em caso de sucesso; o
 * crt0 deixa o retorno em a0 (x10) e para em `_halt` com uma ECALL, que congela
 * o core (halt_o = 1). O testbench espera o halt_o, le a0 pela hierarquia e
 * reporta PASS/FAIL. Uma parada por EBREAK (halt_ebreak_o = 1, ex.:
 * __builtin_trap) tambem e falha.
 * Falha tambem se o PC buscar uma instrucao indefinida (X), o que indica salto
 * para fora do programa, ou se o limite de ciclos estourar.
 *
 * @param MAX_CYCLES Limite de ciclos antes de declarar timeout.
 * @param SWITCH_VAL Valor aplicado nas chaves durante a simulacao.
 */
module tb_program;

    localparam int          MAX_CYCLES = 200_000;
    localparam logic [15:0] SWITCH_VAL = 16'hA5F0;

    logic        clk;
    logic        reset;
    logic [31:0] io_in0_i, io_in1_i, io_in2_i, io_in3_i;
    logic [31:0] io_out0_o, io_out1_o, io_out2_o, io_out3_o;
    logic        halt, halt_ebreak;
    logic [31:0] halt_pc;

    core dut (
        .clk        (clk),
        .reset_i    (reset),
        .io_in0_i   (io_in0_i),
        .io_in1_i   (io_in1_i),
        .io_in2_i   (io_in2_i),
        .io_in3_i   (io_in3_i),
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

    int          cycles;
    logic [31:0] a0;

    initial begin
        io_in0_i = {16'h0, SWITCH_VAL};   // chaves na placa
        io_in1_i = '0;
        io_in2_i = '0;
        io_in3_i = '0;

        // Reset sincrono: mantem reset (ativo alto) por algumas bordas.
        reset = 1'b1;
        repeat (3) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        $display("==============================================================");
        $display(" tb_program: executando programa compilado (riscv-gcc)");
        $display("==============================================================");

        cycles = 0;
        forever begin
            @(negedge clk);   // sinais combinacionais estaveis no meio do ciclo
            if ($isunknown(dut.instruction)) begin
                $display("[FAIL] instrucao indefinida em PC = 0x%08h apos %0d ciclos (salto para fora do programa?)",
                         dut.pc, cycles);
                $display("STATUS: FAILED");
                $finish;
            end
            if (halt) break;
            if (cycles >= MAX_CYCLES) begin
                $display("[FAIL] timeout: %0d ciclos sem parar em _halt (PC = 0x%08h)", cycles, dut.pc);
                $display("STATUS: FAILED");
                $finish;
            end
            cycles++;
        end

        a0 = dut.decoder_inst.register_file_inst.register_file[10];
        if (halt_ebreak) $display(" parada (EBREAK) em PC = 0x%08h apos %0d ciclos", halt_pc, cycles);
        else             $display(" parada (ECALL) em PC = 0x%08h apos %0d ciclos", halt_pc, cycles);
        $display(" a0 (retorno de main) = %0d | LEDs = 0x%04h", $signed(a0), io_out0_o[15:0]);

        if (halt_ebreak) begin
            $display("[FAIL] parada por EBREAK em PC = 0x%08h (esperado ECALL do _halt)", halt_pc);
            $display("STATUS: FAILED");
        end else if (a0 == 32'd0) begin
            $display("[PASS] main() retornou 0");
            $display("STATUS: SUCCESS");
        end else begin
            $display("[FAIL] main() retornou %0d (numero do grupo de teste que falhou)", $signed(a0));
            $display("STATUS: FAILED");
        end
        $finish;
    end

endmodule
