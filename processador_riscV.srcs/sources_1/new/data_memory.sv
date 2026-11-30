`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 06.10.2026 17:35:54
// Design Name: Processador RV32I
// Module Name: data_memory
// Project Name: processador_riscV
// Target Device: Artix-7 Nexys A7-100T
// Tool Version: Vivado 2025.2
// Description: Memoria de dados byte-addressable com suporte a MMIO integrado (Otimizada para Caminho Crítico).
//
// Dependencies: mem_pkg
//
// Revision:
// Revision 0.02 - Suporte a MMIO integrado com registradores de E/S e caminho crítico otimizado.
// Additional Comments:
//   As escritas na RAM e registradores de I/O ocorrem na borda de subida do clock.
//   As leituras (tanto RAM quanto MMIO) sao combinacionais de baixo atraso.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file data_memory.sv
 * @brief Memoria de dados com MMIO embutido para o datapath RV32I.
 *
 * O MMIO (addr[31:28] == 4'h4, registrador por addr[5:2]) tem quatro saidas e
 * quatro entradas genericas de 32 bits; o significado de cada uma na placa e
 * definido no top_core.
 *
 * @param addr_io_i Endereco no espaco de MMIO (addr_i[31:28] == 4'h4),
 *                  calculado pela execution sem esperar o somador.
 * @param addr_page0_i Endereco nos primeiros 4 KiB (addr_i[31:12] == 0),
 *                     idem. Por isso MEM_DEPTH*4 nao pode passar de 4096.
 * @param io_in0_i..io_in3_i Entradas genericas, lidas em 0x4000_0010 + 4k
 *                           (escrita ignorada).
 * @retval io_out0_o..io_out3_o Registradores de saida, escritos (por faixa de
 *                              byte) em 0x4000_0000 + 4k. Somente escrita: a
 *                              leitura desses enderecos devolve 0, o que deixa a
 *                              sintese remover os bits sem pino no top_core.
 */
module data_memory
    import mem_pkg::*;
#(
    parameter int XLEN      = 32,
    parameter int MEM_DEPTH = 1024,
    parameter string MEM_FILE = "data.mem"
)(
    input  logic             clk,
    input  logic             mem_write_i,
    input  mem_width_t       mem_width_i,
    input  mem_signed_t      mem_signed_i,
    input  logic [XLEN-1:0]  addr_i,
    input  logic             addr_io_i,
    input  logic             addr_page0_i,
    input  logic [XLEN-1:0]  data_i,
    output logic [31:0]      ram_word_o,
    output logic [31:0]      io_word_o,
    output logic [127:0]     io_in_all_o,     // PROTOTIPO DL3R: {in3, in2, in1, in0}
    output logic             ram_valid_o,
    
    // Entradas e saídas genéricas de E/S (MMIO)
    input  logic [31:0]      io_in0_i,
    input  logic [31:0]      io_in1_i,
    input  logic [31:0]      io_in2_i,
    input  logic [31:0]      io_in3_i,

    output logic [31:0]      io_out0_o,
    output logic [31:0]      io_out1_o,
    output logic [31:0]      io_out2_o,
    output logic [31:0]      io_out3_o
);

    // RAM interna: array 1-D de words com escrita por faixa de byte (forma que
    // o Vivado infere como RAM distribuida; o array 2-D de bytes virava FFs).
    logic [31:0] mem [0:MEM_DEPTH-1];

    // data.mem tem um byte por token em ordem de endereco; monta as words
    // little-endian a partir de um array temporario.
    logic [7:0] mem_init_bytes [0:MEM_DEPTH*4-1];

    initial begin
        $readmemh(MEM_FILE, mem_init_bytes);
        for (int w = 0; w < MEM_DEPTH; w++)
            mem[w] = {mem_init_bytes[4*w+3], mem_init_bytes[4*w+2],
                      mem_init_bytes[4*w+1], mem_init_bytes[4*w]};
    end

    localparam int ADDR_WIDTH = $clog2(MEM_DEPTH);

    // addr_page0_i so cobre os primeiros 4 KiB.
    if (MEM_DEPTH * 4 > 4096) begin : g_mem_depth_check
        $error("data_memory: MEM_DEPTH*4 (%0d) passa de 4096, limite de addr_page0_i", MEM_DEPTH * 4);
    end

    // =========================================================================
    // DECODIFICAÇÃO DE ENDEREÇOS
    // Mapeamento:
    //   - 0x0000_0000 até MEM_DEPTH*4-1 (0x0000_03FF com MEM_DEPTH = 256, o valor do core) -> RAM Interna
    //   - 0x4xxx_xxxx                -> Espaço de I/O (MMIO)
    // As comparações dos bits altos vêm prontas da execution (addr_io_i,
    // addr_page0_i), sem esperar o carry do somador de endereço.
    // =========================================================================
    logic                  is_io_space;
    logic                  ram_addr_valid;
    logic [3:0]            io_offset;
    logic [ADDR_WIDTH-1:0] word_addr;
    logic [1:0]            byte_offset;

    assign is_io_space    = addr_io_i;
    assign ram_addr_valid = addr_page0_i && (addr_i[11:0] < (MEM_DEPTH * 4));
    assign io_offset   = addr_i[5:2]; // Offset do registrador no bloco de I/O
    assign word_addr   = addr_i[ADDR_WIDTH+1:2];
    assign byte_offset = addr_i[1:0];

    // =========================================================================
    // LÓGICA DE LEITURA DA RAM INTERNA (Assíncrona)
    // =========================================================================
    logic [31:0] ram_word_data;
    logic [31:0] io_data_out;   // palavra lida dos periféricos (definida abaixo)
    logic [31:0] word_data;     // palavra selecionada: RAM ou MMIO
    logic [7:0]  byte_sel;
    logic [15:0] half_sel;
    logic        sign_b;
    logic        sign_h;
    logic [31:0] load_data;

    assign ram_word_o  = mem[word_addr];
    assign ram_valid_o = ram_addr_valid;
    assign io_word_o   = io_data_out;
    assign io_in_all_o = {io_in3_i, io_in2_i, io_in1_i, io_in0_i};

    // =========================================================================
    // LÓGICA DE ESCRITA (Síncrona)
    // =========================================================================
    logic [3:0]  we_byte;
    logic [31:0] wdata;
    logic        ram_write_en;

    always_comb begin
        case (mem_width_i)
            MEM_WIDTH_BYTE: we_byte = 4'b0001 << byte_offset;
            MEM_WIDTH_HALF: we_byte = byte_offset[1] ? 4'b1100 : 4'b0011;
            MEM_WIDTH_WORD: we_byte = 4'b1111;
            default:        we_byte = 4'b1111;
        endcase
    end

    always_comb begin
        case (mem_width_i)
            MEM_WIDTH_BYTE: wdata = {4{data_i[7:0]}};
            MEM_WIDTH_HALF: wdata = {2{data_i[15:0]}};
            MEM_WIDTH_WORD: wdata = data_i;
            default:        wdata = data_i;
        endcase
    end

    // Impede escrita na RAM se o endereço pertencer ao espaço de I/O
    assign ram_write_en = mem_write_i & ~is_io_space & ram_addr_valid;

    always_ff @(posedge clk) begin
        if (ram_write_en) begin
            for (int b = 0; b < 4; b++)
                if (we_byte[b]) mem[word_addr][8*b +: 8] <= wdata[8*b +: 8];
        end
    end

    // Habilitação de escrita das saídas (offsets 0..3); entradas não são graváveis
    logic io_write_out0;
    logic io_write_out1;
    logic io_write_out2;
    logic io_write_out3;

    assign io_write_out0 = mem_write_i && is_io_space && (io_offset == 4'h0);
    assign io_write_out1 = mem_write_i && is_io_space && (io_offset == 4'h1);
    assign io_write_out2 = mem_write_i && is_io_space && (io_offset == 4'h2);
    assign io_write_out3 = mem_write_i && is_io_space && (io_offset == 4'h3);

    // Registradores síncronos das saídas
    initial begin
        io_out0_o = '0;
        io_out1_o = '0;
        io_out2_o = '0;
        io_out3_o = '0;
    end

    // Escrita por faixa de bytes (mesmos we_byte/wdata da RAM): SB/SH alteram
    // apenas os bytes enderecados.
    always_ff @(posedge clk) begin
        for (int b = 0; b < 4; b++) begin
            if (io_write_out0 && we_byte[b]) io_out0_o[8*b +: 8] <= wdata[8*b +: 8];
            if (io_write_out1 && we_byte[b]) io_out1_o[8*b +: 8] <= wdata[8*b +: 8];
            if (io_write_out2 && we_byte[b]) io_out2_o[8*b +: 8] <= wdata[8*b +: 8];
            if (io_write_out3 && we_byte[b]) io_out3_o[8*b +: 8] <= wdata[8*b +: 8];
        end
    end

    // =========================================================================
    // LEITURA DO MMIO: entradas em 0x10..0x1C; saídas (0x00..0x0C) leem 0
    // =========================================================================
    always_comb begin
        case (io_offset)
            4'h4:    io_data_out = io_in0_i;
            4'h5:    io_data_out = io_in1_i;
            4'h6:    io_data_out = io_in2_i;
            4'h7:    io_data_out = io_in3_i;
            default: io_data_out = 32'h0;
        endcase
    end

    // =========================================================================
    // MULTIPLEXADOR DE SAÍDA FINAL (Caminho Crítico Otimizado)
    // =========================================================================


endmodule
