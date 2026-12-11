`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: UTFPR-CP
// Engineer: Vinicius Souza Dias
//
// Create Date: 08.12.2026 16:30:00
// Design Name: Processador RV32I
// Module Name: tb_netlist_program
// Project Name: processador_riscV
// Target Devices: Artix-7 Nexys A7-100T
// Tool Versions: Vivado 2025.2
// Description: Roda um programa no top_core (RTL ou netlist funcsim) e confere
//              o resultado pelos LEDs (protótipo da troca de programa) e a
//              parada por ECALL no fim (LED16 verde).
//
// Dependencies: top_core (RTL de sources_1/new ou netlist gerado pelo
//               scripts/trocar_programa.ps1 -Sim)
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//   Só usa os pinos do top_core, sem hierarquia, para rodar igual no RTL e no
//   netlist funcsim do checkpoint com o programa trocado (onde os nomes
//   internos mudam). No netlist, compilar com o glbl.v e -L unisims_ver.
//////////////////////////////////////////////////////////////////////////////////

/**
 * @file tb_netlist_program.sv
 * @brief Espera o programa escrever o resultado nos LEDs e verifica 0xA5A5.
 *
 * Convenção do `selftest` e do `autoteste_placa`: no fim, `main()` escreve nos
 * LEDs 0xA5A5 (passou) ou 0xE000 | grupo (falhou). Depois do 0xA5A5, main()
 * retorna e o crt0 para o core com uma ECALL: o testbench espera o LED16 verde
 * (led_rgb_1_g) e falha se acender o vermelho (EBREAK) ou se não parar.
 *
 * Com `USE_RESET` = 0 o testbench não aperta o reset: o core parte do estado
 * da configuração (PC = 0 e a instrução registrada = palavra 0 vinda do INIT
 * dos FFs), como na placa. Assim, no netlist, também confere o INIT dos FFs da
 * instrução. No RTL o PC não tem valor inicial (X), por isso o padrão é 1.
 *
 * @param USE_RESET 1 = segura o CPU_RESETN em 0 nas primeiras bordas.
 * @param MAX_CYCLES Limite de ciclos antes de declarar timeout.
 * @param SWITCH_VAL Valor aplicado nas chaves durante a simulação.
 */
module tb_netlist_program #(
    parameter bit USE_RESET = 1'b1
);

    localparam int          MAX_CYCLES = 200_000;
    localparam logic [15:0] SWITCH_VAL = 16'hA5F0;
    localparam logic [15:0] LED_PASS   = 16'hA5A5;

    logic        clk = 1'b0;
    logic        cpu_resetn = ~USE_RESET;
    logic [15:0] led;
    logic [7:0]  c_7_segment, a_7_segment;
    logic        led_rgb_1_r, led_rgb_1_g;
    wire  [10:1] JA;

    top_core dut (
        .clk         (clk),
        .CPU_RESETN  (cpu_resetn),
        .switch      (SWITCH_VAL),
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

    assign JA[10:7] = 4'b1111;      // PULLUP das linhas do PMOD (nada ligado)

    always #5 clk = ~clk;           // 100 MHz

    int cycles, halt_cycles;

    initial begin
        $display("==============================================================");
        $display(" tb_netlist_program: programa no top_core, resultado nos LEDs");
        $display(" reset no inicio: %0d", USE_RESET);
        $display("==============================================================");

        if (USE_RESET) begin
            repeat (3) @(posedge clk);
            @(negedge clk) cpu_resetn = 1'b1;
        end

        for (cycles = 0; cycles < MAX_CYCLES; cycles++) begin
            @(negedge clk);
            if (led == LED_PASS || led[15:13] == 3'b111) break;
        end

        if (cycles >= MAX_CYCLES) begin
            $display("[FAIL] timeout: %0d ciclos sem resultado nos LEDs (LEDs = 0x%04h)", cycles, led);
            $display("STATUS: FAILED");
        end else if (led == LED_PASS) begin
            $display("[PASS] LEDs = 0x%04h apos %0d ciclos", led, cycles);
            // main() retorna e o crt0 para na ECALL: LED16 verde.
            for (halt_cycles = 0; halt_cycles < MAX_CYCLES; halt_cycles++) begin
                @(negedge clk);
                if (led_rgb_1_g || led_rgb_1_r) break;
            end
            if (led_rgb_1_g && !led_rgb_1_r) begin
                $display("[PASS] parada por ECALL (LED16 verde) apos mais %0d ciclos", halt_cycles);
                $display("STATUS: SUCCESS");
            end else if (led_rgb_1_r) begin
                $display("[FAIL] parada por EBREAK (LED16 vermelho)");
                $display("STATUS: FAILED");
            end else begin
                $display("[FAIL] timeout: o core não parou depois do 0xA5A5 (LED16 apagado)");
                $display("STATUS: FAILED");
            end
        end else begin
            $display("[FAIL] LEDs = 0x%04h apos %0d ciclos (grupo %0d falhou)", led, cycles, led[12:0]);
            $display("STATUS: FAILED");
        end
        $finish;
    end

endmodule
