`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 13.12.2026 18:00:00
// Design Name: Processador RV32I
// Module Name: tb_ila_ref
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Referencia do teste 1 (ILA x simulacao): grava em CSV, ciclo a
//              ciclo, os mesmos sinais que a ILA captura na placa.
//
// Dependencies: top_core_ila (laboratorio/rtl), top_core, core e submodulos
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Testbench de laboratorio: nao entra no .xpr nem no run_tb.ps1; quem roda e o
//   scripts/teste1_ila.ps1 -Sim. Usa program_bytes.mem e data.mem do diretorio de
//   execucao. Plano: docs/planos/2026-12-13-teste1-ila.md.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file tb_ila_ref.sv
 * @brief Simula o top_core_ila nas mesmas condicoes da placa e grava xsim_ref.csv.
 *
 * Entradas iguais as da placa no teste: chaves em 0, botoes soltos, linhas do PMOD
 * (JA7..JA10) em 1 (PULLUP do XDC, nada ligado). O CPU_RESET e apertado e solto como
 * na placa; a primeira linha do CSV e o primeiro ciclo com `espera` = 0, o mesmo
 * instante do gatilho da ILA. Cada linha traz o valor dos sinais durante o ciclo
 * (amostrado na borda de descida), que e o que a ILA registra na borda de subida
 * seguinte. Valores em hexadecimal; rf_we e a habilitacao real da escrita no banco
 * (register_write_enable com rd != 0), como o pino WE da LUTRAM sondado na placa.
 * Falha se o PC ou a instrucao tiverem X/Z em algum ciclo gravado.
 *
 * @param +CICLOS=<n>  Ciclos gravados depois da partida (padrao 200000).
 * @param +CSV=<nome>  Arquivo de saida (padrao xsim_ref.csv).
 */
module tb_ila_ref;

    logic        clk;
    logic        cpu_resetn;
    logic [15:0] led;
    logic [7:0]  c_7_segment, a_7_segment;
    logic        led_rgb_1_r, led_rgb_1_g;
    wire  [10:1] JA;

    // ESPERA_BITS pequeno: o filtro do botao conta 16 ciclos em vez de 2^21.
    top_core_ila #(.ESPERA_BITS(4)) dut (
        .clk         (clk),
        .CPU_RESETN  (cpu_resetn),
        .switch      (16'b0),
        .BTNC        (1'b0),
        .BTNU        (1'b0),
        .BTNL        (1'b0),
        .BTNR        (1'b0),
        .BTND        (1'b0),
        .led         (led),
        .c_7_segment (c_7_segment),
        .a_7_segment (a_7_segment),
        .led_rgb_1_r (led_rgb_1_r),
        .led_rgb_1_g (led_rgb_1_g),
        .JA          (JA)
    );
    assign JA[10:7] = 4'b1111;   // PULLUP das linhas do PMOD (nada ligado)

    initial clk = 1'b0;
    always #5 clk = ~clk;        // 100 MHz

    // Sinais sondados pela ILA (mesmos nomes das sondas no teste1_ila.ps1).
    wire [31:0] s_pc        = dut.top_inst.core_inst.pc;
    wire [31:0] s_instr     = dut.top_inst.core_inst.instruction;
    wire        s_rf_we     = dut.top_inst.core_inst.register_write_enable &&
                              (dut.top_inst.core_inst.instruction[11:7] != 5'd0);
    wire [31:0] s_wb_data   = dut.top_inst.core_inst.write_back_data;
    wire        s_mem_we    = dut.top_inst.core_inst.data_memory_write_enable;
    wire [31:0] s_mem_addr  = dut.top_inst.core_inst.data_memory_addr;
    wire        s_mem_io    = dut.top_inst.core_inst.data_memory_addr_io;
    wire [1:0]  s_mem_width = dut.top_inst.core_inst.data_memory_width;
    wire [31:0] s_rs2       = dut.top_inst.core_inst.rs2_data;
    wire        s_taken     = dut.top_inst.core_inst.branch_taken;
    wire        s_espera    = dut.espera;

    int    ciclos, errors, fd;
    string csv;

    initial begin
        if (!$value$plusargs("CICLOS=%d", ciclos)) ciclos = 200000;
        if (!$value$plusargs("CSV=%s", csv)) csv = "xsim_ref.csv";
        errors = 0;

        // Botao solto, apertado e solto de novo (como na placa).
        cpu_resetn = 1'b1;
        repeat (5) @(posedge clk);
        cpu_resetn = 1'b0;
        repeat (10) @(posedge clk);
        cpu_resetn = 1'b1;

        // Partida: primeiro ciclo com espera = 0 (gatilho da ILA).
        do @(negedge clk); while (s_espera !== 1'b0);

        fd = $fopen(csv, "w");
        if (fd == 0) begin
            $display("[FAIL] nao abriu %s", csv);
            $display("==== tb_ila_ref: 1 erro(s) ====");
            $finish;
        end
        $fdisplay(fd, "ciclo,espera,pc,instr,rf_we,wb_data,mem_we,mem_addr,mem_io,mem_width,rs2,taken");
        for (int c = 0; c < ciclos; c++) begin
            if ($isunknown(s_pc) || $isunknown(s_instr)) begin
                if (errors < 5) $display("[FAIL] ciclo %0d: PC/instrucao com X (pc=%h instr=%h)", c, s_pc, s_instr);
                errors++;
            end
            $fdisplay(fd, "%0d,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h", c, s_espera, s_pc, s_instr, s_rf_we,
                      s_wb_data, s_mem_we, s_mem_addr, s_mem_io, s_mem_width, s_rs2, s_taken);
            @(negedge clk);
        end
        $fclose(fd);

        if (errors == 0) $display("[PASS] %s: %0d ciclos desde a partida", csv, ciclos);
        $display("==== tb_ila_ref: %0d erro(s) ====", errors);
        $finish;
    end

endmodule
