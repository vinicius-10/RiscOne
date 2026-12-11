# ECALL/EBREAK param o núcleo (sem interrupções)
Data: 2026-12-11 · Status: concluído

## Objetivo e critério de pronto

`ECALL` e `EBREAK` deixam de ser NOP: congelam o núcleo, que fica parado até o reset. O `core` sai
com um bit de parada, um bit que diz qual das duas instruções foi e o PC da instrução. O `top_core`
acende o LED RGB LED16 (verde = ECALL, vermelho = EBREAK) e troca o display de 7 segmentos pelo PC
em 8 dígitos hexadecimais enquanto estiver parado.

Pronto quando:
- os testbenches que não usam `ECALL` continuam passando (todos menos o `tb_core`, ver Verificação);
- a síntese com `-App placa` mostra o custo em área e em folga, registrado em `docs/TIMING.md`;
- a documentação diz que ECALL/EBREAK param o núcleo.

Sem interrupções, sem CSRs e sem retorno: a única saída é o reset (como o PicoRV32 sem IRQ, ver
`docs/ECALL_EBREAK_NUCLEOS.md`).

## Decisões (dúvida → escolha → motivo)

| Dúvida | Escolha | Motivo |
|---|---|---|
| Como congelar | `control_unit` põe `search_pc_write_o = 0` no `OPCODE_SYSTEM` | O `search` já mantém o PC com `pc_write = 0`. A IMEM é endereçada pelo próximo PC, então a mesma instrução volta para o registrador e a parada se sustenta sem flip-flop novo. O reset continua com prioridade no `pc_sel` |
| Decodificação estrita | Não: só o opcode | No RV32I base, `ECALL` e `EBREAK` são as únicas instruções SYSTEM (CSRs são Zicsr, FENCE é MISC-MEM). Comparar `funct3`, `rs1`, `rd` e `imm` só põe LUTs no caminho do próximo PC |
| Interrupções | Nenhuma | Decisão do usuário |
| Sinais de saída do `core` | `halt_o` (1 bit), `halt_ebreak_o` (1 bit), `halt_pc_o` (32 bits) | `halt_o = ~pc_write`, `halt_ebreak_o = instruction[20]` (0 = ECALL, 1 = EBREAK), `halt_pc_o = pc` (o PC já está parado no `pc_reg`). Tudo combinacional a partir de registradores, sem lógica nova no caminho crítico |
| LED RGB | LED16: verde = ECALL, vermelho = EBREAK, azul apagado; apagado com o núcleo rodando | Escolha do usuário |
| Display | 8 dígitos hexa do PC com o núcleo parado; com ele rodando, continua controlado pelo software (`io_out1`) | Escolha do usuário |
| Driver do display | Módulo novo `display_hex.sv`, adaptado dos módulos do usuário em `D:\valuc\vivado\modules\dispaly`: varredura do `multiplex_display.v` e tabela hexa do `BCD_to_7segment.v`, sem a FSM de conversão em série (~200 FFs) | Escolha do usuário (exige adicionar o arquivo no Vivado). A conversão do dígito ativo é combinacional (~10 LUTs), e o histórico de área do `top_core` não ganha um salto que não é do núcleo |
| Varredura | Contador até 100 000 a 100 MHz: 1 ms por dígito, a tela inteira a cada 8 ms (125 Hz); saídas registradas | Mesma varredura do `multiplex_display.v` do usuário (`D:\valuc\vivado\modules\dispaly`), sem cintilação e sem divisor de clock |
| `crt0` `_halt` → `ecall` | Depois, junto com os testbenches | `tb_program`, `tb_autoteste` e `tb_netlist_program` detectam o fim por `j .` (0x6F) ou pelos LEDs |

## Arquitetura

```text
top_core
├── core
│   ├── search            (sem mudança: pc_write_i = 0 já segura o PC)
│   ├── decoder
│   │   └── control_unit  OPCODE_SYSTEM -> search_pc_write_o = 0
│   └── ...               halt_o = ~pc_write_enable
│                         halt_ebreak_o = instruction[20]
│                         halt_pc_o = pc
├── display_hex (novo)    clk, value_i[31:0] -> seg_o[7:0], an_o[7:0] (ativos em nível baixo)
└── muxes                 c_7_segment/a_7_segment = halt ? display_hex : io_out1[15:0]
                          led_rgb_1_g = halt & ~halt_ebreak
                          led_rgb_1_r = halt &  halt_ebreak
```

## Interfaces

| Módulo | Porta | Dir | Largura/tipo | Descrição |
|---|---|---|---|---|
| `core` | `halt_o` | out | 1 | 1 enquanto a instrução registrada for ECALL/EBREAK (núcleo parado) |
| `core` | `halt_ebreak_o` | out | 1 | `instruction[20]`: 0 = ECALL, 1 = EBREAK; só vale com `halt_o = 1` |
| `core` | `halt_pc_o` | out | 32 | PC da instrução registrada; com `halt_o = 1`, o endereço da ECALL/EBREAK |
| `display_hex` | `clk` | in | 1 | Clock da varredura |
| `display_hex` | `value_i` | in | 32 | Valor mostrado em 8 dígitos hexa (dígito 7 = bits 31:28) |
| `display_hex` | `seg_o` | out | 8 | Catodos CA..CG e DP, ativos em nível baixo (DP apagado) |
| `display_hex` | `an_o` | out | 8 | Anodos, ativos em nível baixo, um por vez |
| `top_core` | `led_rgb_1_r` | out | 1 | LED16 vermelho (pino N15) |
| `top_core` | `led_rgb_1_g` | out | 1 | LED16 verde (pino M16) |

O azul (R12) fica comentado no XDC; não entra porta sem uso.

## Controle

| Instrução | Antes | Depois |
|---|---|---|
| `ECALL` / `EBREAK` (opcode `1110011`) | NOP, PC + 4 | Sem escrita em registrador ou memória, `search_pc_write_o = 0`: PC parado |
| Demais SYSTEM (CSRs, `MRET`, `WFI`: fora do RV32I) | NOP | Também param, porque a decodificação é só pelo opcode |
| Demais opcodes | sem mudança | sem mudança |

Nenhum encoding novo nos packages.

## Temporização

- `pc_write` deixa de ser constante 1, e a síntese passa a manter o mux `pc_reg` no `pc_sel`. A
  entrada nova vem do `instr_reg[6:0]` (registrador, 1 LUT de comparação), mas entra no mesmo LUT
  final do `pc_sel`, que endereça a IMEM. Esse LUT está na família `proximo_pc` (hoje −0,174 ns). É o
  risco a medir. O `pc_sel` passa a ter 6 entradas por bit (reset, pc_write, desvio, new_pc, pc_next,
  pc_reg): ainda cabe num LUT6.
- Critério de comparação: uma rodada antes e outra depois fica perto do ruído de posicionamento, então
  a conclusão vem dos níveis de lógica e do atraso de lógica da família `proximo_pc` e de o `pc_sel`
  continuar com um LUT6 por bit, não só do WNS. Se ficar no limite, rodar mais diretivas antes de
  pensar na alternativa com CE.
- `halt_o`, `halt_ebreak_o` e `halt_pc_o` vão para os pinos: são caminhos sem restrição de saída
  (como os LEDs de hoje) e não entram no relatório de setup.
- `display_hex`: contador de 17 bits, seletor de dígito de 3 bits, mux 8:1 de nibble, tabela de 7
  segmentos e 16 FFs de saída. Fica isolado do datapath.
- Base medida (tag `base_parada`, `-App placa`, 2026-12-11): WNS −0,224 ns, TNS −1,594 ns,
  1890 LUTs, 99 FFs. A mesma medição se repete depois (tag `parada`).
- Observação: o programa da placa não tem `ECALL`, mas a IMEM é gravável (janela `0x2000_0000`), então
  a síntese não pode apagar a lógica de parada por conhecer a ROM.

## Verificação (testbench primeiro)

**Pedido do usuário: não editar os testbenches agora.** Então nesta etapa:
- regressão: `run_tb.ps1` completo. Esperado: 11/12 passam, e o **`tb_core` falha** porque testa
  `add("ecall (NOP)", ...)` (linha 378) e espera PC + 4. Com a mudança, o PC fica preso nessa linha:
  o laço do testbench (limite de 1000 ciclos) imprime `[FAIL]` de próximo PC a cada ciclo, depois
  "programa nao chegou ao halt" e "instrucao nunca executada" para as seguintes, e termina com
  `$finish` (não trava). É a falha esperada, e o teste novo a substitui depois.
- conferido em 2026-12-11: nenhum `.lst` dos programas (`selftest`, `autoteste_perifericos`,
  `autoteste_placa`, `leds`, `asm_exemplo`) tem `ecall`, `ebreak`, CSR, `mret` ou `wfi`, então os
  testes de programa não param antes da hora.
- consequência: com o `tb_core` vermelho, o RTL fica **sem commit** até a etapa de testbenches
  (o `fazer-commit` exige `run_tb.ps1` passando).
- conferência manual de uma vez (sem salvar testbench): simular um programa de 3 instruções com
  `ECALL`/`EBREAK` num teste descartável no scratchpad, fora do projeto, e checar PC parado,
  `halt_o`, `halt_ebreak_o`, LED e display. Só se o usuário quiser.

Etapa de testbenches (feita em 2026-12-11, `run_tb.ps1` 12/12 PASS):
- `tb_core`: a entrada `ecall (NOP)` saiu; o programa termina numa ECALL (`K_HALT`). O laço confere
  `halt_o = 0` em toda instrução normal; `check_halt` confere por 20 ciclos `halt_o = 1`,
  `halt_ebreak_o`, `halt_pc_o`, PC fixo e que registradores, RAM e saídas MMIO não mudam. Depois o
  reset volta o PC a 0 e o programa segue; por fim uma EBREAK gravada no endereço 0 para o core
  logo após o reset, com `halt_ebreak_o = 1`.
- `tb_control_unit`: testes 36–38 (ECALL, EBREAK, CSRRW) esperam `pc_write = 0` e o resto no
  default. `tb_decoder`: teste 21 (ECALL).
- `crt0`: `_halt` passou de `j _halt` para `ecall`. `tb_program` espera o `halt_o` (falha se a
  parada for por EBREAK); `tb_netlist_program` liga `led_rgb_1_r/g` e, depois do `0xA5A5` nos LEDs,
  espera o LED16 verde. `tb_autoteste` não mudou (o `autoteste_perifericos` não retorna).
- Não coberto por testbench: o conteúdo do display de 7 segmentos com o PC (`display_hex`); conferir
  na placa.

## Arquivos

| Arquivo | Mudança |
|---|---|
| `sources_1/new/control_unit.sv` | Caso `OPCODE_SYSTEM`: `search_pc_write_o = 1'b0`; atualizar o cabeçalho (`@retval search_pc_write_o`) |
| `sources_1/new/core.sv` | Portas `halt_o`, `halt_ebreak_o`, `halt_pc_o` e as três atribuições; cabeçalho |
| `sources_1/new/display_hex.sv` | Novo: varredura e decodificação hexa, no padrão de cabeçalho/Doxygen |
| `sources_1/new/top_core.sv` | Portas `led_rgb_1_r/g`, instância do `display_hex`, mux do display e LED |
| `constrs_1/imports/constraints/Nexys-A7-100T-Master.xdc` | Descomentar `led_rgb_1_g` (M16) e `led_rgb_1_r` (N15) |
| `scripts/run_tb.ps1` | `'display_hex'` na lista de fontes do `tb_netlist_program` (não é testbench) |
| `scripts/synth.ps1` | `'display_hex'` na lista fixa `$Mods`, antes do `top_core` (sem mudança de parâmetros, saídas ou códigos de saída: o contrato com a extensão não muda) |

## Passos de execução (ordem)

1. `control_unit` e `core` (parada e portas).
2. `display_hex.sv` e `top_core` (LED e mux do display); XDC; `run_tb.ps1` e `synth.ps1` (listas de módulos).
3. `run_tb.ps1` completo (esperado: só o `tb_core` falha, pelo motivo acima).
4. `synth.ps1 -Tag parada -App placa` em segundo plano; comparar com `base_parada` (WNS, família
   `proximo_pc`, LUTs, FFs) e registrar em `docs/TIMING.md`.
5. Documentação.

## Ações do usuário no Vivado

- Adicionar `sources_1/new/display_hex.sv` como fonte de projeto (desmarcar "Copy sources into
  project").
- O XDC já está no projeto, sem ação.
- Gerar o bitstream no GUI (ou `synth.ps1 -SaveDcp` para ter uma base nova para o
  `trocar_programa.ps1`; as bases antigas não têm as portas do LED).

## Documentação a atualizar

- `docs/ESPEC_RV32I.md`: linhas 11, 50 e 261 (ECALL/EBREAK param), interface do `core` e do
  `top_core`, `display_hex`.
- `docs/DOCUMENTACAO_PROJETO.md`: linha 29, §8.1 item 1 (a decisão de 31/10 muda só para
  ECALL/EBREAK: parada, sem trap), linha 198 (`tb_core`, depois da etapa de testes).
- `README.md`: linhas 111, 119 e 197.
- `CLAUDE.md`: item "ECALL/EBREAK/FENCE are NOPs" em "Out of scope"; LED RGB e display no
  mapeamento do `top_core`.
- Skill `rv32i-programas`: `ecall`/`ebreak` param o núcleo (não usar como syscall); `fence` continua
  NOP.
- `docs/TIMING.md`: medição antes/depois.

## Riscos e fora do escopo

- Risco: a família `proximo_pc` piorar (o LUT do `pc_sel` ganha uma entrada). Se piorar, uma
  alternativa a medir é tirar o `pc_write` do `pc_sel` e segurar o `pc_reg` e o `instr_reg` pelo enable
  dos flip-flops (CE), que não fica em série com o endereço da IMEM. Os dois precisam do CE, porque a
  IMEM seguiria lendo `pc + 4`. Isso é decisão para depois da medição.
- O `tb_core` fica falhando até a etapa de testbenches.
- Fora do escopo: interrupções, CSRs (`mepc`/`mcause`), retorno da parada sem reset, trap de
  instrução ilegal e de desalinhamento (continua valendo a decisão de 31/10/2026), troca do `crt0`.
