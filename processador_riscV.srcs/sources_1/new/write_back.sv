`timescale 1ns / 1ps
// PROTOTIPO DL2: alinhamento do load + write-back com a estrutura forcada (keep):
//   RAM -> (b0 | sinal) -> mux final -> banco: no maximo 2 LUTs depois da RAM;
//   carry do bit 11 -> (from_ram | c1 | c2) -> mux final: 2 LUTs depois do carry.
module write_back import mem_pkg::*; #(
    parameter int XLEN = 32,
    parameter int RAM_BYTES = 1024
)(
    input  logic [XLEN-1:0] alu_result_i,
    input  logic [31:0]     ram_word_i,
    input  logic [31:0]     io_word_i,
    input  logic [127:0]    io_in_all_i,
    input  logic            mem_to_reg_i,
    input  mem_width_t      mem_width_i,
    input  mem_signed_t     mem_signed_i,
    input  logic [11:0]     addr_low_i,      // addr[11:0] (somador)
    input  logic            carry_i,         // carry do bit 11 de rs1 + imm
    input  logic            ram_okA_i,       // pagina 0 se carry = 1
    input  logic            ram_okB_i,       // pagina 0 se carry = 0
    input  logic            io_okA_i,
    input  logic            io_okB_i,
    output logic [XLEN-1:0] wb_data_o
);
    logic is_b, is_h, is_w, sgn;
    logic [1:0] off;
    assign is_b = (mem_width_i == MEM_WIDTH_BYTE);
    assign is_h = (mem_width_i == MEM_WIDTH_HALF);
    assign is_w = ~is_b & ~is_h;
    assign sgn  = (mem_signed_i == MEM_SIGNED);
    assign off  = addr_low_i[1:0];

    // MMIO: cada entrada e alinhada antes (offset de byte, largura e sinal ja
    // prontos); o registrador (addr[5:2]) escolhe por ultimo.
    function automatic logic [31:0] io_align(input logic [31:0] w, input logic [1:0] o,
                                             input logic b, input logic h, input logic s);
        logic [7:0]  ib;
        logic [15:0] ih;
        case (o)
            2'b00: ib = w[7:0];
            2'b01: ib = w[15:8];
            2'b10: ib = w[23:16];
            2'b11: ib = w[31:24];
        endcase
        ih = o[1] ? w[31:16] : w[15:0];
        if (b)      return {{24{s & ib[7]}}, ib};
        else if (h) return {{16{s & ih[15]}}, ih};
        else        return w;
    endfunction

    logic [31:0] io_al [4];
    logic [31:0] io_load;
    always_comb begin
        for (int k = 0; k < 4; k++) io_al[k] = io_align(io_in_all_i[32*k +: 32], off, is_b, is_h, sgn);
        io_load = (addr_low_i[5:4] == 2'b01) ? io_al[addr_low_i[3:2]] : 32'b0;
    end
    // Regiao: uma LUT depois do carry.
    logic in_ram_low;
    assign in_ram_low = (addr_low_i < RAM_BYTES);

    (* keep = "true" *) logic from_ram;
    assign from_ram = mem_to_reg_i & (carry_i ? ram_okA_i : ram_okB_i) & in_ram_low;

    // Codigos dos bytes altos para um load da RAM (antecipados) e o final.
    logic [1:0] k1, k2;
    always_comb begin
        if (!mem_to_reg_i)          k1 = 2'd3;
        else if (is_b)              k1 = sgn ? 2'd2 : 2'd3;
        else if (is_h && off[1])    k1 = 2'd1;
        else                        k1 = 2'd0;
        if (!mem_to_reg_i)          k2 = 2'd3;
        else if (is_w)              k2 = 2'd0;
        else                        k2 = sgn ? 2'd2 : 2'd3;
    end
    logic ram_ok;
    assign ram_ok = (carry_i ? ram_okA_i : ram_okB_i) & in_ram_low;
    (* keep = "true" *) logic [1:0] c1, c2;
    assign c1 = ram_ok ? k1 : 2'd3;
    assign c2 = ram_ok ? k2 : 2'd3;

    // Lado que nao depende da RAM: ALU, MMIO ou zero (load fora do mapa).
    logic io_hit;
    assign io_hit = carry_i ? io_okA_i : io_okB_i;
    (* keep = "true" *) logic [31:0] other;
    assign other = mem_to_reg_i ? (io_hit ? io_load : 32'b0) : alu_result_i;

    // Lado da RAM.
    logic [1:0] l0, ls;
    assign l0 = is_b ? off : (is_h ? {off[1], 1'b0} : 2'b00);
    assign ls = is_b ? off : {off[1], 1'b1};

    (* keep = "true" *) logic [7:0] b0;
    (* max_fanout = 8 *)  logic       sign_raw;
    always_comb begin
        case (l0)
            2'b00: b0 = ram_word_i[7:0];
            2'b01: b0 = ram_word_i[15:8];
            2'b10: b0 = ram_word_i[23:16];
            2'b11: b0 = ram_word_i[31:24];
        endcase
        case (ls)
            2'b00: sign_raw = ram_word_i[7];
            2'b01: sign_raw = ram_word_i[15];
            2'b10: sign_raw = ram_word_i[23];
            2'b11: sign_raw = ram_word_i[31];
        endcase
    end

    always_comb begin
        for (int i = 0; i < 8; i++)
            wb_data_o[i] = from_ram ? b0[i] : other[i];
        for (int j = 0; j < 8; j++) begin
            case (c1)
                2'd0: wb_data_o[8+j] = ram_word_i[8+j];
                2'd1: wb_data_o[8+j] = ram_word_i[24+j];
                2'd2: wb_data_o[8+j] = sign_raw;
                2'd3: wb_data_o[8+j] = other[8+j];
            endcase
        end
        for (int i = 16; i < 32; i++) begin
            case (c2)
                2'd0:    wb_data_o[i] = ram_word_i[i];
                2'd2:    wb_data_o[i] = sign_raw;
                default: wb_data_o[i] = other[i];
            endcase
        end
    end
endmodule
