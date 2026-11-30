`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 22.09.2026 13:11:55
// Design Name: Processador rv32i
// Module Name: search
// Project Name:  processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: vivado 2025.2
// Description: Bloco responsável por realizar a busca de instruções na memória de instruções e enviar para o decodificador
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file search.sv
 * @brief Módulo de busca de instruções do processador RV32I.
 *
 * Mantém o contador de programa (PC), calcula o próximo PC (PC + 4 ou o destino
 * de um desvio) e entrega a instrução do PC atual. O próximo PC (`pc_sel`)
 * endereça a memória de instruções (ROM combinacional) e, na mesma borda, vai
 * para o registrador do PC enquanto a palavra lida vai para o registrador da
 * instrução. Assim, depois de cada borda, `instr_o` é sempre a instrução do
 * endereço `pc_o`. Continua monociclo (uma instrução por ciclo): a leitura da
 * ROM só passa para o fim do ciclo anterior.
 *
 * Na configuração da FPGA, o PC nasce 0 (valor padrão dos FFs) e o registrador
 * da instrução nasce com a palavra 0 de `MEM_FILE`, então a placa parte sem
 * reset.
 *
 * Próximo PC (`pc_sel`):
 * - reset_i = 1 => 0 (o PC zera e a instrução registrada passa a ser a palavra 0).
 * - pc_write_i = 0 => o PC atual (a mesma palavra é registrada de novo).
 * - pc_write_i = 1 e pc_branch_i = 0 => PC + 4.
 * - pc_write_i = 1 e pc_branch_i = 1 => new_pc_i.
 *
 * @param XLEN Largura do barramento de dados e do endereço do PC. Valor padrão: 32.
 * @param MEM_DEPTH Profundidade da memória de instruções. Valor padrão: 1024.
 * @param MEM_FILE Arquivo de inicialização da memória de instruções.
 * @param clk Sinal de clock do módulo. PC e instrução são atualizados na borda de subida.
 * @param new_pc_i Destino do desvio ou salto.
 * @param pc_write_i Habilita a atualização do contador de programa; em 0, o PC é mantido.
 * @param pc_branch_i Sinal de controle do tipo de atualização do PC. 0 = incrementa; 1 = carrega new_pc_i.
 * @param reset_i Reset síncrono ativo em nível alto: na borda, PC = 0 e instrução = palavra 0.
 * @retval instr_o Instrução do endereço atual do PC, registrada na mesma borda que o PC.
 * @retval pc_o Valor atual do contador de programa. Valor padrão após reset: 0.
 * @retval pc_next Próximo PC sequencial (PC + 4).
 */

module search import pre_pkg::*; #(
    parameter int XLEN      = 32,
    parameter int MEM_DEPTH = 1024,
    parameter string MEM_FILE = "program_bytes.mem"
)(
    input  logic              clk,         // Sinal de clock
    input  logic              reset_i,     // Reset síncrono ativo em nível alto
    input  logic              pc_write_i,  // Enable para atualização do PC
    input  logic              pc_branch_i, // Seleção de desvio (1 = salto, 0 = PC+4)
    input  logic [XLEN-1:0]   new_pc_i,    // Endereço de destino do salto/branch
    output logic [XLEN-1:0]   instr_o,     // Instrução do PC atual (registrada)
    output logic [XLEN-1:0]   pc_o,        // PC da instrução atual
    output logic [XLEN-1:0]   pc_next,     // Próximo PC sequencial (PC + 4)
    output logic [31:0]       imm_o,       // PROTOTIPO D: imediato pre-decodificado
    output ctrl_t             ctrl_o       // PROTOTIPO D: controle pre-decodificado
);

    logic [XLEN-1:0] pc_reg;
    logic [XLEN-1:0] pc_sel;      // próximo PC: vai para o PC e para o endereço da ROM
    logic [XLEN-1:0] rom_data;    // palavra de pc_sel lida da memória de instruções
    logic [XLEN-1:0] instr_reg;   // instrução do PC atual, registrada junto com o PC

    // Valor inicial da instrução: a palavra 0 do programa (o PC nasce 0). O
    // arquivo é lido aqui só para esse valor; a ROM fica na instruction_memory.
    // O xsim avisa (VRFC 10-2921) por instr_reg ter initial e always_ff: é o
    // mesmo padrão das saídas MMIO e vira o INIT dos FFs na síntese.
    logic [XLEN-1:0] rom_init [0:MEM_DEPTH-1];
    (* rom_style = "distributed" *) logic [31:0] imm_rom  [0:MEM_DEPTH-1];
    (* rom_style = "distributed" *) logic [$bits(ctrl_t)-1:0] ctrl_rom [0:MEM_DEPTH-1];
    logic [31:0]     imm_reg;
    ctrl_t           ctrl_reg;
    initial begin
        $readmemh(MEM_FILE, rom_init);
        instr_reg = rom_init[0];
        imm_reg   = imm_of(rom_init[0]);
        ctrl_reg  = ctrl_of(rom_init[0]);
    end
    for (genvar w = 0; w < MEM_DEPTH; w++) begin : g_dec
        assign imm_rom[w]  = imm_of(rom_init[w]);
        assign ctrl_rom[w] = ctrl_of(rom_init[w]);
    end
    assign imm_o  = imm_reg;
    assign ctrl_o = ctrl_reg;
    localparam int AW = $clog2(MEM_DEPTH);

    // Atribuições combinacionais de saída
    assign pc_o    = pc_reg;
    assign pc_next = pc_reg + 32'd4;
    assign instr_o = instr_reg;

    // PROTOTIPO DR: duas leituras em paralelo (PC + 4 e destino), cada uma com a
    // instrucao e as colunas pre-decodificadas; a decisao do desvio so escolhe.
    logic [XLEN-1:0] rom_seq, rom_tgt;
    logic [AW-1:0]   wa_seq, wa_tgt;
    assign wa_seq = pc_next[AW+1:2];
    assign wa_tgt = new_pc_i[AW+1:2];
    logic [31:0] imm_seq, imm_tgt;
    ctrl_t       ctrl_seq, ctrl_tgt;
    assign imm_seq  = imm_rom[wa_seq];
    assign imm_tgt  = imm_rom[wa_tgt];
    assign ctrl_seq = ctrl_rom[wa_seq];
    assign ctrl_tgt = ctrl_rom[wa_tgt];

    always_comb begin
        if (reset_i)
            pc_sel = '0;
        else if (pc_write_i)
            pc_sel = pc_branch_i ? new_pc_i : pc_next;
        else
            pc_sel = pc_reg;
    end

    always_ff @(posedge clk) begin
        pc_reg <= pc_sel;
        if (reset_i) begin
            instr_reg <= rom_init[0];
            imm_reg   <= imm_rom[0];
            ctrl_reg  <= ctrl_rom[0];
        end else if (pc_write_i) begin
            if (pc_branch_i) begin
                instr_reg <= rom_tgt;
                imm_reg   <= imm_tgt;
                ctrl_reg  <= ctrl_tgt;
            end else begin
                instr_reg <= rom_seq;
                imm_reg   <= imm_seq;
                ctrl_reg  <= ctrl_seq;
            end
        end
    end

    instruction_memory #(.XLEN(XLEN), .MEM_DEPTH(MEM_DEPTH), .MEM_FILE(MEM_FILE))
        instr_mem (.addr_i(pc_next), .instr_o(rom_seq));
    instruction_memory #(.XLEN(XLEN), .MEM_DEPTH(MEM_DEPTH), .MEM_FILE(MEM_FILE))
        instr_mem_tgt (.addr_i(new_pc_i), .instr_o(rom_tgt));
endmodule
