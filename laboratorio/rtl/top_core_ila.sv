`timescale 1ns / 1ps

/**
 * @brief Top de laboratório do teste 1 (ILA × simulação): top_core com partida pelo botão de reset.
 *
 * Só para o bitstream de debug (não entra no .xpr nem no core). Depois da configuração do FPGA o core
 * fica preso em reset (PC = 0, executando só a palavra 0, `li sp,1024`, que não muda o estado ao se
 * repetir) até o primeiro aperto do CPU_RESET. Depois que o botão é solto e fica 2^ESPERA_BITS ciclos
 * sem voltar a 0 (filtro do repique do contato: ~21 ms com 21 bits), `espera` cai e o core parte do
 * mesmo estado da simulação (registradores e RAM com o valor do initial), com a ILA já armada
 * esperando esse instante (gatilho: `espera` = 0). Depois da partida o botão volta a ser o reset
 * normal (que não restaura registradores nem RAM).
 *
 * A ILA (`ila_teste1`, IP gerado pelo scripts/teste1_ila.ps1 -Bit) é instanciada aqui, fora do
 * top_inst (fica fora do Pblock pb_core). As sondas são sinais internos do core lidos por referência
 * hierárquica (top_inst.core_inst.<sinal>), sem mudar o RTL do core; a ordem dos probes é a do
 * sondas.txt e os nomes são as colunas do xsim_ref.csv (tb_ila_ref). Só entra na síntese
 * (`ifdef SYNTHESIS`): o xsim não conhece o IP.
 *
 * @param ESPERA_BITS Largura do contador do filtro (a simulação usa um valor pequeno).
 * @param clk        Clock de 100 MHz da placa (direto, sem MMCM).
 * @param CPU_RESETN Botão de reset (ativo em 0): o primeiro aperto libera a partida.
 * Demais portas: iguais às do top_core.
 */
module top_core_ila #(
    parameter int ESPERA_BITS = 21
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

    // Botão sincronizado (entrada assíncrona).
    (* ASYNC_REG = "TRUE" *) logic [1:0] botao_sync = 2'b11;
    logic botao_n;
    assign botao_n = botao_sync[1];

    // espera = 1 desde a configuração até o botão ser apertado e ficar solto 2^ESPERA_BITS ciclos.
    (* keep = "true" *) logic espera = 1'b1;
    logic                    apertado = 1'b0;
    logic [ESPERA_BITS-1:0]  conta    = '0;

    always_ff @(posedge clk) begin
        botao_sync <= {botao_sync[0], CPU_RESETN};
        if (espera) begin
            if (!botao_n) begin
                apertado <= 1'b1;
                conta    <= '0;
            end else if (apertado) begin
                conta <= conta + 1'b1;
                if (&conta) espera <= 1'b0;
            end
        end
    end

    top_core top_inst (
        .clk        (clk),
        .CPU_RESETN (CPU_RESETN & ~espera),   // preso em reset enquanto espera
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

`ifdef SYNTHESIS
    // Sondas (bit 0 do PC fica de fora: é sempre 0 e a síntese o remove).
    logic [31:0] s_pc, s_instr, s_wb_data, s_rs2, s_mem_addr;
    logic        s_rf_we, s_mem_we, s_espera, s_taken, s_mem_io;
    logic [1:0]  s_mem_width;

    assign s_pc        = top_inst.core_inst.pc;
    assign s_instr     = top_inst.core_inst.instruction;
    assign s_rf_we     = top_inst.core_inst.register_write_enable &&
                         (top_inst.core_inst.instruction[11:7] != 5'd0);   // escrita efetiva (rd != x0)
    assign s_wb_data   = top_inst.core_inst.write_back_data;
    assign s_mem_we    = top_inst.core_inst.data_memory_write_enable;
    assign s_rs2       = top_inst.core_inst.rs2_data;
    assign s_espera    = espera;
    assign s_taken     = top_inst.core_inst.branch_taken;
    assign s_mem_addr  = top_inst.core_inst.data_memory_addr;
    assign s_mem_io    = top_inst.core_inst.data_memory_addr_io;
    assign s_mem_width = top_inst.core_inst.data_memory_width;

    ila_teste1 ila_inst (
        .clk    (clk),
        .probe0 (s_pc[31:1]),    // pc (31 bits: valor = PC/2)
        .probe1 (s_instr),       // instr
        .probe2 (s_rf_we),       // rf_we
        .probe3 (s_wb_data),     // wb_data
        .probe4 (s_mem_we),      // mem_we
        .probe5 (s_rs2),         // rs2
        .probe6 (s_espera),      // espera (gatilho = 0)
        .probe7 (s_taken),       // taken
        .probe8 (s_mem_addr),    // mem_addr
        .probe9 (s_mem_io),      // mem_io
        .probe10(s_mem_width)    // mem_width
    );
`endif
endmodule
