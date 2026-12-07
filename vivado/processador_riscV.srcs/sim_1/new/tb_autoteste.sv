`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 07.12.2026 12:00:00
// Design Name: Processador RV32I
// Module Name: tb_autoteste
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Executa no core o software/apps/autoteste_perifericos e confere
//              LEDs, display de 7 segmentos, botoes, chaves e PMOD.
//
// Dependencies: core e todos os seus submodulos e pacotes
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Usa os arquivos program_bytes.mem e data.mem do diretorio de execucao
//   (o scripts/run_tb.ps1 compila o app e copia os .mem).
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file tb_autoteste.sv
 * @brief Testbench do autoteste de periféricos (programa que nunca termina).
 *
 * O programa roda uma rodada de testes no reset e fica num laço que varre o
 * display, o teclado do PMOD e os botões. O testbench:
 *  1. espera LEDs = 0xA5A5 e confere a tela final "End PASS";
 *  2. troca as páginas (BTNR) e confere chaves, botões e uma tecla do PMOD;
 *  3. BTNC repete a rodada; BTNU liga o modo contínuo (contador sobe, erros = 0) e BTND para;
 *  4. com uma chave ligada, a rodada tem de falhar no grupo 16 (LEDs = 0xE010).
 *
 * O PMOD é modelado como as linhas com pull-up (1111) e, quando `tecla_on`, a
 * tecla '5' do PmodKYPD: com a coluna JA2 (io_out2[1]) em 0, a linha JA8
 * (io_in2[1]) vai a 0.
 *
 * Para a simulação não levar milhões de ciclos, o testbench acha na DMEM o
 * marcador "ESPE" (g_espera em main.c) e reduz a espera por dígito.
 *
 * @param MAX_ESPERA Limite de ciclos de cada espera antes de declarar timeout.
 * @param ESPERA_SIM Iterações por dígito usadas na simulação.
 * @param SEGURA     Ciclos com um botão apertado (e depois solto).
 */
module tb_autoteste;

    localparam int          MAX_ESPERA = 400_000;
    localparam int          ESPERA_SIM = 20;
    localparam int          SEGURA     = 60_000;
    localparam logic [31:0] MARCADOR   = 32'h4553_5045;   // "ESPE"

    // Segmentos ativos em 1 (bit 0 = a ... bit 6 = g, bit 7 = ponto), como no main.c.
    localparam logic [7:0] HEX [16] = '{8'h3F, 8'h06, 8'h5B, 8'h4F, 8'h66, 8'h6D, 8'h7D, 8'h07,
                                        8'h7F, 8'h6F, 8'h77, 8'h7C, 8'h39, 8'h5E, 8'h79, 8'h71};
    localparam logic [7:0] S_E = 8'h79, S_N = 8'h54, S_D = 8'h5E, S_P = 8'h73, S_A = 8'h77,
                           S_S = 8'h6D, S_R = 8'h50, S_C = 8'h39, S_H = 8'h74, S_B = 8'h7C,
                           S_T = 8'h78, S_MENOS = 8'h40, S_NADA = 8'h00, S_PONTO = 8'h80;

    logic        clk;
    logic        reset;
    logic [31:0] io_in0_i, io_in1_i, io_in2_i, io_in3_i;
    logic [31:0] io_out0_o, io_out1_o, io_out2_o, io_out3_o;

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
        .io_out3_o  (io_out3_o)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;   // 100 MHz

    // Modelo do PMOD: pull-up nas linhas e, opcionalmente, a tecla '5' (coluna JA2, linha JA8).
    logic tecla_on;
    always_comb io_in2_i = {28'b0, 2'b11, ~(tecla_on & ~io_out2_o[1]), 1'b1};

    int          erros;
    logic [7:0]  tela [8];   // segmentos (ativos em 1) capturados; tela[0] = display da direita

    // ---------------------------------------------------------------- utilitários

    /** @brief Espera LEDs == valor (ou desiste após MAX_ESPERA ciclos). */
    task automatic espera_leds(input logic [15:0] valor, input string oque);
        int c = 0;
        while (io_out0_o[15:0] !== valor && c < MAX_ESPERA) begin
            @(negedge clk);
            c++;
        end
        if (io_out0_o[15:0] === valor) begin
            $display("[PASS] %s: LEDs = 0x%04h (%0d ciclos)", oque, valor, c);
        end else begin
            $display("[FAIL] %s: LEDs = 0x%04h, esperado 0x%04h", oque, io_out0_o[15:0], valor);
            erros++;
        end
    endtask

    /** @brief Índice do único ânodo aceso (ativo em 0), ou -1. */
    function automatic int digito_aceso(input logic [7:0] anodos);
        for (int i = 0; i < 8; i++)
            if (anodos == ~(8'h01 << i)) return i;
        return -1;
    endfunction

    /** @brief Captura uma varredura completa (dígitos 0 a 7, nessa ordem) do display. */
    task automatic captura_tela();
        int c = 0, d;
        // começa no dígito 0 de uma varredura nova
        while (digito_aceso(io_out1_o[15:8]) == 0 && c < MAX_ESPERA) begin @(negedge clk); c++; end
        while (digito_aceso(io_out1_o[15:8]) != 0 && c < MAX_ESPERA) begin @(negedge clk); c++; end
        for (int i = 0; i < 8; i++) begin
            while (digito_aceso(io_out1_o[15:8]) != i && c < MAX_ESPERA) begin @(negedge clk); c++; end
            tela[i] = ~io_out1_o[7:0];
        end
        if (c >= MAX_ESPERA) begin
            $display("[FAIL] display: varredura não completou em %0d ciclos", MAX_ESPERA);
            erros++;
        end
    endtask

    /** @brief Confere a tela capturada (esp[7] = display da esquerda). */
    task automatic confere_tela(input logic [7:0] esp [8], input string oque);
        bit ok = 1;
        for (int i = 0; i < 8; i++) if (tela[i] !== esp[i]) ok = 0;
        if (ok) $display("[PASS] display %s", oque);
        else begin
            $display("[FAIL] display %s", oque);
            for (int i = 7; i >= 0; i--)
                $display("        dígito %0d: segmentos 0x%02h, esperado 0x%02h", i, tela[i], esp[i]);
            erros++;
        end
    endtask

    /** @brief Valor hex do dígito (sem o ponto), ou -1 se não for um dígito hex. */
    function automatic int valor_hex(input logic [7:0] seg);
        for (int v = 0; v < 16; v++) if (seg[6:0] == HEX[v][6:0]) return v;
        return -1;
    endfunction

    /** @brief Lê 4 dígitos hex da tela capturada, do dígito base+3 (mais significativo) ao base. */
    function automatic int le_hex4(input int base);
        int v = 0;
        for (int i = 3; i >= 0; i--) begin
            if (valor_hex(tela[base + i]) < 0) return -1;
            v = (v << 4) | valor_hex(tela[base + i]);
        end
        return v;
    endfunction

    /** @brief Aperta e solta um botão (bit de io_in1). */
    task automatic aperta(input int bit_btn);
        io_in1_i[bit_btn] = 1'b1;
        repeat (SEGURA) @(negedge clk);
        io_in1_i[bit_btn] = 1'b0;
        repeat (SEGURA) @(negedge clk);
    endtask

    localparam int B_C = 0, B_U = 1, B_L = 2, B_R = 3, B_D = 4;

    // ---------------------------------------------------------------- sequência

    logic [7:0] esp [8];
    int         achou, rod1, rod2, err1;

    initial begin
        erros    = 0;
        tecla_on = 1'b0;
        io_in0_i = '0;   // chaves todas em 0
        io_in1_i = '0;
        io_in3_i = '0;

        // Reduz a espera por dígito: acha o marcador "ESPE" na DMEM (g_espera em main.c).
        #1;
        achou = 0;
        for (int w = 0; w < 255; w++)
            if (dut.data_memory_inst.mem[w] == MARCADOR) begin
                dut.data_memory_inst.mem[w + 1] = ESPERA_SIM;
                achou = 1;
            end
        if (!achou) begin
            $display("[FAIL] marcador de g_espera não encontrado na DMEM");
            erros++;
        end

        reset = 1'b1;
        repeat (3) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        $display("==============================================================");
        $display(" tb_autoteste: autoteste de periféricos (autoteste_perifericos)");
        $display("==============================================================");

        // 1. rodada do reset
        espera_leds(16'hA5A5, "rodada do reset");
        captura_tela();
        esp = '{S_S, S_S, S_A, S_P, S_NADA, S_D, S_N, S_E};   // esp[0] = direita: "End PASS"
        confere_tela(esp, "página 0: End PASS");

        // 2. páginas: chaves, botões e tecla do PMOD
        aperta(B_R);
        captura_tela();
        esp = '{HEX[0], HEX[0], HEX[0], HEX[0], S_NADA, S_NADA, S_H, S_C};   // "Ch  0000"
        confere_tela(esp, "página 1: chaves");

        aperta(B_R);
        captura_tela();
        esp = '{S_MENOS, S_NADA, S_NADA, HEX[0], HEX[0], S_NADA, S_T, S_B};  // "bt 00  -"
        confere_tela(esp, "página 2: sem tecla");

        tecla_on = 1'b1;
        captura_tela();
        captura_tela();   // a tecla é atualizada a cada 4 colunas varridas
        esp[0] = HEX[5];
        confere_tela(esp, "página 2: tecla 5 do PMOD");
        tecla_on = 1'b0;
        captura_tela();
        captura_tela();

        // 3. BTNC repete a rodada (LEDs vão a 0 e voltam)
        io_in1_i[B_C] = 1'b1;
        espera_leds(16'h0000, "BTNC inicia a rodada");
        espera_leds(16'hA5A5, "BTNC: rodada repetida");
        io_in1_i[B_C] = 1'b0;
        repeat (SEGURA) @(negedge clk);

        // modo contínuo: BTNU liga (vai para a página 3), contador muda e erros = 0.
        // O contador avança durante a varredura, então os dígitos de uma captura
        // vêm de voltas diferentes: confere só que mudou, não quanto.
        aperta(B_U);
        captura_tela();
        rod1 = le_hex4(4);
        err1 = le_hex4(0);
        captura_tela();
        rod2 = le_hex4(4);
        if (rod1 >= 0 && rod2 >= 0 && rod2 != rod1 && err1 == 0 && le_hex4(0) == 0 && tela[0][7])
            $display("[PASS] modo contínuo: rodadas 0x%04h -> 0x%04h, erros 0", rod1, rod2);
        else begin
            $display("[FAIL] modo contínuo: rodadas %0d -> %0d, erros %0d (ponto = %b)",
                     rod1, rod2, err1, tela[0][7]);
            erros++;
        end
        if (io_out0_o[15:0] !== 16'hA5A5) begin
            $display("[FAIL] modo contínuo: LEDs = 0x%04h", io_out0_o[15:0]);
            erros++;
        end

        aperta(B_D);
        captura_tela();
        rod1 = le_hex4(4);
        captura_tela();
        rod2 = le_hex4(4);
        if (rod1 >= 0 && rod2 == rod1 && !tela[0][7])
            $display("[PASS] BTND para o modo contínuo (rodadas = 0x%04h)", rod1);
        else begin
            $display("[FAIL] BTND: rodadas %0d -> %0d (ponto = %b)", rod1, rod2, tela[0][7]);
            erros++;
        end

        // 4. chave ligada: a rodada tem de falhar no grupo 16
        io_in0_i = 32'h0000_0001;
        io_in1_i[B_C] = 1'b1;
        espera_leds(16'h0000, "BTNC com chave ligada");
        espera_leds(16'hE010, "chave ligada -> falha no grupo 16");
        io_in1_i[B_C] = 1'b0;
        captura_tela();
        esp = '{HEX[0], HEX[1], S_R, S_E, S_NADA, S_D, S_N, S_E};   // "End Er10"
        confere_tela(esp, "página 0: End Er10");

        $display("--------------------------------------------------------------");
        if (erros == 0) begin
            $display(" Resumo: todos os testes passaram");
            $display("STATUS: SUCCESS");
        end else begin
            $display(" Resumo: %0d erro(s)", erros);
            $display("STATUS: FAILED");
        end
        $finish;
    end

endmodule
