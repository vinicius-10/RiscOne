# RiscOne — processador RISC-V RV32I monociclo

![Linguagem](https://img.shields.io/badge/Linguagem-SystemVerilog-orange)
![ISA](https://img.shields.io/badge/ISA-RV32I-informational)
![FPGA](https://img.shields.io/badge/FPGA-Nexys%20A7--100T-red)
![Ferramenta](https://img.shields.io/badge/Vivado-2025.2-lightgrey)
![Status do Projeto](https://img.shields.io/badge/Status-Em%20desenvolvimento-yellow)
![Tipo](https://img.shields.io/badge/Tipo-Acadêmico-blue)
![Licença](https://img.shields.io/badge/Licença-MIT-green)

Processador RISC-V RV32I monociclo em SystemVerilog, feito como Trabalho de Conclusão de Curso, para a placa Digilent Nexys A7-100T (FPGA Artix-7 `xc7a100tcsg324-1`).

- **Roda a 100 MHz:** o timing fecha após o roteamento com folga (WNS) de +0,091 ns, usando ~1160 LUTs, 98 flip-flops e nenhuma BRAM. Histórico em [TIMING.md](docs/TIMING.md).
- **Periféricos da placa** (LEDs, display de 7 segmentos, switches, botões, PMOD) acessados como endereços de memória (MMIO).
- **Programas em C ou assembly**, compilados com o `riscv-none-elf-gcc`.

## Sumário

**Neste README**

- [Organização do repositório](#organização-do-repositório)
- [Arquitetura](#arquitetura)
- [ISA suportada](#isa-suportada)
- [Memórias e mapa MMIO](#memórias-e-mapa-mmio)
- [Pré-requisitos](#pré-requisitos)
- [Como simular](#como-simular)
- [Como compilar um programa](#como-compilar-um-programa)
- [Síntese e placa](#síntese-e-placa)
- [Limitações conhecidas](#limitações-conhecidas)
- [Licença](#licença)

**Documentos em [`docs/`](docs/)**

O RTL é a fonte da verdade; a ESPEC é atualizada junto com ele e é o melhor ponto de partida para entender o datapath em detalhe.

- [DOCUMENTACAO_PROJETO.md](docs/DOCUMENTACAO_PROJETO.md): requisitos, arquitetura, decisões de projeto e de escopo.
- [ESPEC_RV32I.md](docs/ESPEC_RV32I.md): especificação alinhada ao RTL (codificações, imediatos, sinais de controle, interfaces dos módulos, ligações do `core`, MMIO).
- [TIMING.md](docs/TIMING.md): histórico de timing e área, caminhos críticos e experimentos de otimização.
- [COMPARACAO_NUCLEOS.md](docs/COMPARACAO_NUCLEOS.md): comparação com núcleos RISC-V monociclo de terceiros.
- [REFERENCIAS_ARTIGOS.md](docs/REFERENCIAS_ARTIGOS.md): artigos sobre otimização de circuitos e processadores RISC-V em FPGA.
- [CONTRATO_SCRIPTS.md](docs/CONTRATO_SCRIPTS.md): descritor `processador.json` e histórico do contrato entre os scripts para a extensão do VS Code.
- [planos/](docs/planos/): planos das mudanças maiores no RTL.

## Organização do repositório

O repositório foi organizado para facilitar tanto o desenvolvimento quanto a replicação do projeto: além do RTL, ele traz os programas de teste e as ferramentas para compilá-los, os scripts de simulação e síntese, a documentação de desenvolvimento, a comparação com outros núcleos, o texto do TCC e a configuração do Claude Code usada no desenvolvimento.

```text
RiscOne
├── .claude/                  configuração do Claude Code (instruções, skills e permissões)
├── comparacao/               comparação com outros núcleos RISC-V (RELATORIO.md e resultados.csv)
├── docs/                     documentação de desenvolvimento (lista no Sumário)
├── scripts/                  scripts auxiliares
│   ├── run_tb.ps1            compila e roda os 10 testbenches
│   ├── synth.ps1             síntese e implementação em batch: relatório de timing e área
│   ├── familias.tcl          agrupa os caminhos do relatório de timing (usado pelo synth.ps1)
│   └── build_tcc.ps1         compila o LaTeX de tcc/ com o TeX Live 2021
├── software/                 programas que rodam no processador
│   ├── build_sw.ps1          compila um programa C/assembly e gera os dois .mem (programa e dados)
│   ├── common/               arquivos comuns a todos os programas: startup (pilha e chamada do main),
│   │                         linker script, endereços do MMIO e funções básicas de memória
│   └── apps/                 os programas (um por pasta)
├── tcc/                      texto da monografia em LaTeX
├── processador.json          descritor do processador para os scripts e a extensão do VS Code (docs/CONTRATO_SCRIPTS.md)
└── vivado/                   projeto Vivado (processador_riscV.xpr)
    └── processador_riscV.srcs/
        ├── sources_1/new/          RTL e packages
        ├── sources_1/imports/new/  program_bytes.mem e data.mem usados pelo projeto
        ├── sim_1/new/              testbenches
        └── constrs_1/              constraints da Nexys A7
```

As demais pastas `vivado/processador_riscV.*` (`.runs`, `.sim`, `.cache`, ...) e `build/` são saídas geradas pelas ferramentas.

## Arquitetura

O RTL está organizado na seguinte hierarquia de módulos:

```text
top_core (pinos da Nexys A7)
└── core (integração do datapath)
    ├── search ── instruction_memory
    ├── decoder
    │   ├── register_file
    │   ├── imm_gen
    │   └── control_unit
    ├── execution ── alu
    ├── data_memory (RAM + MMIO)
    └── write_back
```

**Monociclo:** cada instrução é buscada, decodificada, executada e tem o resultado gravado em um único ciclo de clock, sem pipeline. O PC, a instrução registrada, as escritas no banco de registradores e as escritas na RAM/MMIO acontecem na borda de subida do clock; o resto é combinacional. A memória de instruções é lida com o **próximo** PC e o `search` registra a instrução na mesma borda que o PC, então cada ciclo já começa com a instrução pronta.

| Módulo | Papel |
|---|---|
| `top_core` | Liga clock e reset ao core (invertendo `CPU_RESETN`) e conecta os periféricos da placa às entradas e saídas genéricas de 32 bits do core. |
| `core` | Conecta os blocos e distribui dados e controles. Parâmetros: largura, profundidade e arquivos de inicialização das memórias. |
| `search` | PC, `PC+4` e escolha do próximo PC (reset, sequencial ou destino de desvio); registra o PC e a instrução. |
| `instruction_memory` | ROM de instruções com leitura combinacional, inicializada por `$readmemh`. |
| `decoder` | Extrai `rd`, `rs1`, `rs2` e instancia banco de registradores, gerador de imediatos e unidade de controle. |
| `control_unit` | Decodifica opcode/funct3/funct7 e gera os controles da ALU, desvios, memória, PC e write-back. |
| `register_file` | 32 registradores; `x0` nasce zero e nunca é escrito; duas leituras combinacionais e uma escrita síncrona. |
| `imm_gen` | Monta e estende os imediatos nos formatos I, S, B, U e J. |
| `execution` | Muxes de operando, ALU, destino de desvio/salto e comparador dedicado de desvio (`rs1` × `rs2`, escolhido pelo `funct3`). |
| `alu` | Soma/subtração, lógicas, SLT/SLTU, deslocamentos e passagem do operando B. |
| `data_memory` | RAM endereçada por byte (byte/halfword/word, com ou sem sinal) e registradores MMIO. |
| `write_back` | Escolhe entre o resultado da ALU e o dado da memória para gravar no banco. |

## ISA suportada

O processador executa **37 das 40 instruções** do conjunto base RV32I. Das 3 restantes, FENCE não faz nada (NOP), e ECALL e EBREAK param o núcleo até o reset: o LED16 acende (verde = ECALL, vermelho = EBREAK) e o display de 7 segmentos mostra o PC da instrução.

- **Inteiro registrador-registrador:** ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND.
- **Inteiro imediato:** ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI.
- **Loads:** LB, LH, LW, LBU, LHU.
- **Stores:** SB, SH, SW.
- **Desvios:** BEQ, BNE, BLT, BGE, BLTU, BGEU.
- **Outras:** LUI, AUIPC, JAL, JALR.
- **NOP (No Operation):** FENCE (não há ordenação de memória).
- **Parada:** ECALL, EBREAK congelam o PC até o reset (sem CSRs, traps nem retorno).
- Opcodes desconhecidos e codificações inválidas (ex.: `funct7` da extensão M, `JALR` com `funct3 ≠ 000`) também viram NOP, sem trap.

Codificações, formatos de imediato e sinais de controle de cada instrução: [ESPEC_RV32I.md](docs/ESPEC_RV32I.md).

## Memórias e mapa MMIO

Arquitetura Harvard: memórias de instruções e de dados separadas, as duas começando no endereço 0.

| Memória | Tamanho | Endereços | Inicialização |
|---|---|---|---|
| Instruções (ROM) | 1024 palavras (4 KiB, `INSTR_MEM_DEPTH`) | `0x000`–`0xFFF` | `program_bytes.mem` |
| Dados (RAM) | 256 palavras (1 KiB, `DATA_MEM_DEPTH`) | `0x000`–`0x3FF` | `data.mem` |

A pilha começa no topo da RAM (`0x400`). Como loads não leem a memória de instruções, constantes (`.rodata`) ficam na RAM.

Os periféricos são acessados por MMIO (*memory-mapped I/O*): o programa lê e escreve neles com loads e stores comuns, em endereços reservados. O MMIO é reconhecido quando `addr[31:28] == 4'h4` (base `0x4000_0000`); o registrador é escolhido por `addr[5:2]`. O core tem 4 saídas e 4 entradas genéricas de 32 bits, e o `top_core` decide o que cada uma liga na placa:

| Endereço | Leitura | Escrita | Na placa |
|---|---|---|---|
| `0x4000_0000` | 0 (somente escrita) | `io_out0` | LEDs `[15:0]` |
| `0x4000_0004` | 0 (somente escrita) | `io_out1` | Display 7 seg `[15:0]` |
| `0x4000_0008` | 0 (somente escrita) | `io_out2` | Colunas PMOD `[3:0]` |
| `0x4000_000C` | 0 (somente escrita) | `io_out3` | livre |
| `0x4000_0010` | `io_in0` | — | Switches `[15:0]` |
| `0x4000_0014` | `io_in1` | — | Botões `[4:0]` |
| `0x4000_0018` | `io_in2` | — | Linhas PMOD `[3:0]` |
| `0x4000_001C` | `io_in3` | — | livre (lê 0) |

## Pré-requisitos

- **Vivado 2025.2** (simulação com xsim e síntese). Os scripts procuram em `D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin`; outro caminho vai em `-VivadoBin` ou `$env:VIVADO_BIN`.
- **xPack `riscv-none-elf-gcc` 15.2.0** (só para compilar programas). Outro caminho vai em `-GccBin` ou `$env:RISCV_GCC_BIN`.
- Windows com PowerShell (os scripts são `.ps1`).

## Como simular

Os testbenches se autoverificam: imprimem `[PASS]`/`[FAIL]` e um resumo com o número de erros.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1            # todos
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1 tb_alu     # um (ou vários)
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1 -List      # nomes disponíveis
```

São 11 testbenches: um por bloco (`tb_alu`, `tb_control_unit`, `tb_data_memory`, `tb_decoder`, `tb_execution`, `tb_instruction_fetch`, `tb_register_file`, `tb_write_back`), o de sistema `tb_core`, que roda no core um programa cobrindo as 37 instruções, o MMIO e instruções inválidas, o `tb_program`, que compila um programa C e o executa até o fim, e o `tb_autoteste`, que roda o `autoteste_perifericos` simulando chaves, botões e um teclado no PMOD e confere LEDs e display. Os logs ficam em `build/sim/<tb>/`.

## Como compilar um programa

Os programas ficam em [`software/apps/`](software/apps/) e o código comum (startup, linker script, MMIO) em [`software/common/`](software/common/).

| App | Conteúdo |
|---|---|
| `selftest` | autoteste em C para simulação |
| `autoteste_placa` | autoteste que usa as 37 instruções; programa instalado na placa |
| `autoteste_perifericos` | autoteste do `autoteste_placa` + vetores do caminho crítico + LEDs, display, chaves, botões e PMOD; repete com BTNC e tem modo contínuo (BTNU/BTND) |
| `calculadora` | soma, subtração, multiplicação e divisão de dois números de 8 bits lidos das chaves, resultado no display |
| `leds` | demonstração simples: LEDs seguem as chaves |
| `asm_exemplo` | modelo de programa em assembly puro |

```powershell
powershell -ExecutionPolicy Bypass -File .\software\build_sw.ps1 selftest            # gera software/build/selftest/*.mem, .elf, .lst
powershell -ExecutionPolicy Bypass -File .\software\build_sw.ps1 leds -Install       # também instala os .mem no projeto Vivado
powershell -ExecutionPolicy Bypass -File .\scripts\run_tb.ps1 tb_program -App leds   # roda o app no core em simulação
```

Flags: `-march=rv32i -mabi=ilp32`, sem biblioteca padrão (multiplicação e divisão vêm da `libgcc`). O `main` retorna em `a0` e o `crt0` para o processador em `_halt` com uma `ecall` (LED16 verde e o PC no display).

## Síntese e placa

- **Projeto Vivado:** `vivado/processador_riscV.xpr`, top `top_core`, constraints em `vivado/processador_riscV.srcs/constrs_1/imports/constraints/Nexys-A7-100T-Master.xdc`. O bitstream é gerado pela GUI.
- **Medição de timing e área:** `scripts/synth.ps1` roda síntese e implementação em modo batch (sem mexer no `.xpr`) e grava o resumo em `build/synth/<tag>/resumo.txt`.
- **Reset:** o botão `CPU_RESETN` (ativo baixo) é invertido no `top_core` e força o próximo PC a 0. Registradores e RAM não são limpos. Na carga do FPGA o PC já começa em 0, então a placa roda sem apertar reset.

## Limitações conhecidas

Decisões de escopo, não defeitos (detalhes em [DOCUMENTACAO_PROJETO.md §8](docs/DOCUMENTACAO_PROJETO.md#8-decisões-de-escopo-e-questões-resolvidas)):

- Sem traps, CSRs nem exceções: FENCE e instruções inválidas viram NOP; ECALL e EBREAK só param o núcleo (sem retorno).
- Acessos desalinhados (halfword/word) não são suportados e não geram trap; destinos de desvio só têm o bit 0 zerado.
- Loads não leem a memória de instruções (Harvard).
- `.data` é carregado só com o bitstream: o reset da CPU não o restaura.

## Licença

[MIT](LICENSE).
