# Siglas e termos do projeto

Glossário das siglas usadas no RTL, nos scripts, nos `docs/` e nas conversas do projeto.

## Processador e conjunto de instruções

| Sigla | Significado | No projeto |
| :-- | :-- | :-- |
| RISC-V | *Reduced Instruction Set Computer*, quinta geração | Arquitetura (ISA) aberta implementada pelo core |
| RV32I | RISC-V 32 bits, conjunto base de inteiros | As 37 instruções implementadas |
| ISA | *Instruction Set Architecture* | Conjunto de instruções e sua codificação |
| PC | *Program Counter* | Endereço da instrução atual (`pc_reg` no `search`) |
| IMEM | *Instruction Memory* | Memória de instruções, 4 KiB (`instruction_memory`) |
| DMEM | *Data Memory* | Memória de dados, 1 KiB (`data_memory`) |
| RF | *Register File* | Banco de 32 registradores (`register_file`) |
| ALU | *Arithmetic Logic Unit* | Unidade lógica e aritmética (`alu`) |
| CU | *Control Unit* | Unidade de controle (`control_unit`) |
| MMIO | *Memory-Mapped I/O* | Periféricos acessados por load/store em `0x4000_0000` |
| CSR | *Control and Status Register* | Registradores de controle (não implementados) |
| rs1, rs2 | *Register source* 1 e 2 | Registradores lidos pela instrução |
| rd | *Register destination* | Registrador escrito pela instrução |
| imm | *Immediate* | Constante codificada na instrução |
| funct3, funct7 | Campos de função de 3 e 7 bits | Escolhem a operação dentro de um opcode |
| `crt0` | *C runtime 0* | Código de partida: pilha, `.bss`, chama `main` |

## Instruções citadas

| Sigla | Significado | O que faz |
| :-- | :-- | :-- |
| SW | *Store Word* | Grava uma palavra (32 bits) na memória |
| SH | *Store Halfword* | Grava meia palavra (16 bits) |
| SB | *Store Byte* | Grava um byte |
| LW, LH, LB | *Load Word / Halfword / Byte* | Leem 32, 16 ou 8 bits (com extensão de sinal) |
| LHU, LBU | *Load Halfword / Byte Unsigned* | Leem 16 ou 8 bits sem sinal |
| ADDI | *Add Immediate* | Soma registrador + imediato |
| LUI | *Load Upper Immediate* | Carrega os 20 bits altos de um registrador |
| AUIPC | *Add Upper Immediate to PC* | PC + imediato nos bits altos |
| JAL | *Jump And Link* | Salto que guarda o endereço de retorno |
| JALR | *Jump And Link Register* | Salto para registrador + imediato |
| BEQ, BNE | *Branch if Equal / Not Equal* | Desvio por igualdade |
| BLT, BGE | *Branch if Less Than / Greater or Equal* | Desvio com sinal |
| BLTU, BGEU | Idem, *Unsigned* | Desvio sem sinal |
| SLT, SLTU | *Set Less Than (Unsigned)* | rd = 1 se rs1 < rs2 |
| ECALL, EBREAK | *Environment Call / Breakpoint* | Chamada ao sistema / depuração (NOP aqui) |
| FENCE | — | Ordenação de memória (NOP aqui) |
| MRET | *Machine Return* | Retorno de trap (não implementado) |
| NOP | *No Operation* | Instrução sem efeito (`addi x0, x0, 0`) |

## FPGA e Vivado

| Sigla | Significado | No projeto |
| :-- | :-- | :-- |
| FPGA | *Field-Programmable Gate Array* | O chip Artix-7 da Nexys A7 |
| RTL | *Register-Transfer Level* | Descrição do hardware em SystemVerilog |
| LUT | *Look-Up Table* | Célula lógica básica da FPGA (6 entradas no Artix-7) |
| LUTRAM | *LUT RAM* (ou RAM distribuída) | LUTs usadas como memória; DMEM e IMEM do protótipo A |
| BRAM | *Block RAM* | Memória dedicada de 36 Kb, leitura síncrona |
| FF | *Flip-Flop* | Registrador de 1 bit |
| MUXF7, MUXF8 | Multiplexadores dedicados do slice | Juntam saídas de LUTs (memórias grandes) |
| CARRY4 | Cadeia de carry de 4 bits | Somadores e comparadores |
| DSP | *Digital Signal Processor* (bloco) | Multiplicadores dedicados (não usados) |
| MMCM | *Mixed-Mode Clock Manager* | Gerador de clock (não usado; último recurso) |
| XPM | *Xilinx Parameterized Macros* | Macros de memória da AMD (usadas no protótipo B) |
| ILA | *Integrated Logic Analyzer* | Analisador lógico dentro da FPGA |
| XADC | *Xilinx Analog-to-Digital Converter* | Lê temperatura e tensões do chip |
| JTAG | *Joint Test Action Group* | Interface usada pela USB para programar a FPGA |
| QSPI | *Quad Serial Peripheral Interface* | Flash de configuração da placa |
| SPI | *Serial Peripheral Interface* | Barramento serial (bootloader do protótipo C) |
| UART | *Universal Asynchronous Receiver-Transmitter* | Serial pela USB (descartada para o bootloader) |
| PMOD | *Peripheral Module* | Conectores de expansão da placa |
| `.xpr` | *Xilinx Project* | Arquivo de projeto do Vivado (não editar) |
| `.dcp` | *Design Checkpoint* | "Fotografia" do projeto em uma etapa (síntese, roteado) |
| `.bit` | *Bitstream* | Arquivo que configura a FPGA |
| `.mmi` | *Memory Map Information* | Mapa das BRAMs para o `updatemem` |
| XDC | *Xilinx Design Constraints* | Pinos, clock e restrições |
| ECO | *Engineering Change Order* | Edição de um projeto já implementado |
| INIT | Valor inicial | Conteúdo de LUTs, LUTRAMs, BRAMs e FFs no bitstream |
| `STARTUPE2` | Primitiva de configuração do 7-series | Dá acesso ao clock da flash (protótipo C) |
| xsim | Simulador do Vivado | Roda os testbenches |
| tb | *Testbench* | Banco de testes (`tb_*.sv`) |

## Timing

| Sigla | Significado | No projeto |
| :-- | :-- | :-- |
| WNS | *Worst Negative Slack* | Pior folga; ≥ 0 = fecha o timing |
| TNS | *Total Negative Slack* | Soma das folgas negativas |
| WHS | *Worst Hold Slack* | Pior folga de *hold* |
| Fmax | Frequência máxima | Clock máximo estimado |
| P&R | *Place and Route* | Posicionamento e roteamento |

## Software

| Sigla | Significado | No projeto |
| :-- | :-- | :-- |
| ELF | *Executable and Linkable Format* | Executável gerado pelo gcc |
| GCC | *GNU Compiler Collection* | `riscv-none-elf-gcc` |
| ABI | *Application Binary Interface* | `ilp32` (convenção de chamada) |
| `.text` | Seção de código | Vai para a IMEM |
| `.data` | Seção de dados iniciados | Vai para a DMEM |
| `.rodata` | Dados só de leitura | Constantes; ficam na DMEM (Harvard) |
| `.bss` | Dados zerados | Zerados pelo `crt0` |
| KiB | Kibibyte | 1024 bytes |
| MSB, LSB | *Most / Least Significant Bit* | Bit mais / menos significativo |
