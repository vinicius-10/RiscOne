# ECALL e EBREAK em outros núcleos RV32I

Levantamento feito em 2026-12-11, no ramo `interrupcoes`, para saber como outros núcleos tratam
`ECALL` (`0x00000073`) e `EBREAK` (`0x00100073`). As duas instruções usam o opcode SYSTEM
`1110011` com `funct3 = 000` e diferem só no `imm[0]`. Neste núcleo as duas são NOP por decisão
de 2026-10-31 (sem traps; ver `docs/DOCUMENTACAO_PROJETO.md` §8).

Fontes:

- Rodada 1: os 14 núcleos de `docs/COMPARACAO_NUCLEOS.md`, lidos no código-fonte local
  (worktree `processador_riscV_comparacao`, `comparacao/NN_*/repo`).
- Rodada 2: núcleos conhecidos fora dessa lista, lidos direto no GitHub (ramo principal em
  2026-12-11). Os números de linha não foram conferidos; o texto cita arquivo e sinal.

## 1. Foi o filtro?

Em boa parte, sim. A comparação só aceitou núcleos **monociclo** RV32I de terceiros. Isso puxa a
amostra para projetos didáticos que implementam as 37 instruções "úteis" e deixam o opcode
SYSTEM de fora. Nenhum dos 14 faz trap em hardware sintetizável. O único que chega perto é o
basic_rv32s, na versão 46F mais nova, que não foi a medida.

Fora desse filtro, os núcleos maduros (SERV, Kronos, Steel/RVX, NEORV32, Potato, Clarvi,
riscv-mini) fazem trap de verdade.

Ressalva importante: **nenhum deles faz trap sendo "RV32I puro"**. Para tratar ECALL/EBREAK pela
especificação privilegiada é preciso `mtvec`, `mepc` e `mcause`, que são CSRs, então todos
acrescentam pelo menos um subconjunto do Zicsr (e quase sempre MRET). Os únicos núcleos
estritamente RV32I sem CSR são os que não fazem trap:

- FemtoRV32 Quark lê o contador de ciclos.
- PicoRV32 com `ENABLE_IRQ=0` para o núcleo.
- riscv-simple-sv deixa os sinais de controle em `x`.

## 2. Rodada 1: os núcleos da comparação (todos monociclo)

| # | Núcleo | O que acontece com ECALL/EBREAK | Onde |
|---|---|---|---|
| 00 | Este TCC | NOP (decisão de projeto) | `control_unit` |
| 01 | Asghar | Não decodifica; cai no `default` sem escrita: NOP | — |
| 02 | Zongo | `default` sem escrita: NOP | `control.v:102` |
| 03 | Rudi | Tem os casos de ECALL/EBREAK (confere imm, rs1, funct3, rd), mas o corpo é `-- TODO` e o ramo ficou aninhado por engano dentro do `case func7` do opcode OP. Nunca casa e cai no `others`: NOP | `decode.vhd:509-522` |
| 04 | Shyam | `default` com `regwrite=0`: NOP | `main_decoder.v` |
| 05 | basic_rv32s (medido, 672fe02, 37F/43F) | `Exception_Detector.v` existe mas não é instanciado (`.trapped(1'b0)`, `.trap_target(32'b0)`). `Control_Unit.v:254` trata `funct3=0` sem escrita: NOP | ver §3 |
| 06 | Hariesh | Decodifica `OP_I_ECALL_TYPE` explicitamente como NOP; ignora o funct3, então CSRs também viram NOP | `CoreControlUnit.sv:303` |
| 07 | Pequeno-Risco-5 | Só 5 opcodes e `case` **sem `default`**: latch repete os sinais da instrução anterior, inclusive `memory_write`. **Não é NOP** | `control_unit.v` |
| 08 | cdlavila | Mesmo problema: `case` sem `default`, latch | `ControlUnit.sv` |
| 09 | Casacuberta | `FUNCT3_ECALL_EBREAK: ; // NOP`; outros funct3 de SYSTEM só fazem `$display` | `core_control_unit.v:609` |
| 10 | Semi-Edge | `default: // Safe defaults (NOP-like)` | `RISCV_Single_Cycle_Core.v:139` |
| 11 | BRISC-V | `SYSCALL = 7'b1110011` definido e não usado; sem escrita: NOP | — |
| 12 | Wildcat (Chisel) | ECALL e EBREAK viram `isECall` (não distingue), que vai para `io.stop`, um sinal de parada para os testes. O simulador ISA (`SimRV.scala`) faz trap real no modo Linux | `Functions.scala:85-88`, `SingleCycle.scala:65` |
| 13 | Poli | `default` sem escrita: NOP | — |
| 14 | marslan6 | `when others` zera tudo: NOP | `Controller.vhd:182` |

Resumo: 10 tratam como NOP, 2 viram latch (comportamento indefinido), 1 usa como sinal de parada
de teste, 1 tem o detector mas desligado.

## 3. O caso encontrado no meio: basic_rv32s 46F

A versão medida (commit 672fe02, variantes 37F/43F) tem os blocos de exceção mas não os liga:

- `Exception_Detector.v` marca `trapped=1` para opcode `1110011` com funct3 = 0, e o `imm[0]`
  escolhe `TRAP_EBREAK` (`2'b01`) ou `TRAP_ECALL` (`2'b10`).
- Nas instâncias de topo esse módulo não aparece, e a entrada `trapped` está amarrada em 0.
- A 43F tem `CSR_File.v` com `mtvec` (reset `0x1000`), `mepc` e `mcause`.

No HEAD do repositório (69f8f12), o topo `RV32I46F.v` instancia `ExceptionDetector` e
`TrapController`. O `Trap_Controller.v` é uma FSM de vários ciclos que segura o PC
(`trap_done=0`) enquanto:

1. grava `mepc`;
2. grava `mcause`: 11 = ECALL, 3 = EBREAK, 4/6 = load/store desalinhado;
3. lê `mtvec` e salta para lá.

Diferenças em relação à especificação:

- **EBREAK** não vai para `mtvec`: entra em `debug_mode` e passa a executar instruções vindas de
  uma UART de depuração (`dbg_instruction`).
- **MRET** volta para `{mepc[31:2], 2'b0} + 4`, ou seja, o próprio hardware pula a instrução que
  causou o trap. Pela especificação, `mepc` aponta para a ECALL e o *software* soma 4.
- A ECALL tem estados de espera (`MEM/WB/RTRE_STANDBY`) que só fazem sentido no pipeline.

Ressalva: no HEAD, `Trap_Controller.v` tem portas de pipeline (`ID_pc`, `EX_pc`, `MEM_pc`,
`WB_pc`), mas o `RV32I46F.v` o instancia com `.pc`. Pelo que se lê, a 46F monociclo não
elaboraria como está. **Não foi testado.**

Interesse para este trabalho: é o único exemplo monociclo da amostra com trap, e mostra que,
mesmo monociclo, o autor precisou de uma FSM multiciclo para gravar os CSRs e trocar o PC.

## 4. Rodada 2: núcleos fora da comparação

| Núcleo | Microarq. | ISA | ECALL | EBREAK | `mepc` / `mcause` | Retorno |
|---|---|---|---|---|---|---|
| SERV (olofk) | bit-serial | RV32I + Zicsr (M, C opcionais) | trap | trap | `mepc` = PC da instrução; `mcause` 11 / 3 | MRET restaura `mie` ← `mpie` |
| Kronos (SonalPinto) | 3 estágios | RV32I + Zicsr + Zifencei | trap | trap (mesmo caminho) | `mepc` = PC; 11 / 3; `mtval` = PC no EBREAK | MRET (`RETURN → JUMP`) |
| Steel / RVX (rafaelcalcada) | 3 estágios | RV32I + Zicsr (C, M opcionais, padrão 0) | trap | trap | `mepc` = PC; 11 em M, 8 em U / 3; `mtval` = PC no EBREAK | MRET (`TRAP_RETURN`) |
| NEORV32 (stnolting) | multiciclo | RV32I + Zicsr sempre ligado; demais extensões opcionais | trap | trap, ou modo debug se `dcsr.ebreakm` (Sdext) | `mepc` = PC; causa depende do privilégio | MRET |
| Potato (skordal) | pipeline 5 est. | RV32I + CSRs (só modo M) | trap | trap | `mepc` = PC; 11 / 3 | MRET troca `ie`/`ie1` (não segue a spec à risca) |
| Clarvi (Cambridge) | pipeline | RV32I + modo M mínimo | trap | trap | `mepc` = PC; `ECALL_M` / `BREAK` | MRET |
| riscv-mini (Berkeley) | 3 estágios | RV32I + CSRs (spec privilegiada antiga) | trap | trap | `mepc` = PC; 8+PRV / 3; vetor fixo `0x100` + PRV·64 | ERET (`0x10000073`, não é o MRET atual) |
| Sodor 1-stage (Berkeley) | monociclo | RV32I + CSRs | entregue ao `CSRFile` do rocket-chip | idem | não conferido (código no rocket-chip) | MRET via `evec` |
| PicoRV32 (YosysHQ) | multiciclo | RV32I (M, C, IRQ opcionais) | `ENABLE_IRQ=0`: sinal `trap` e o núcleo **para**; `=1`: IRQ 1 | igual à ECALL (não distingue) | **sem CSRs**: `q0` = endereço de retorno, `q1` = máscara de IRQs; vetor `PROGADDR_IRQ` | instrução própria `retirq` |
| DarkRISCV | 2/3 estágios | RV32I (RV32E, MUL parciais, CSRs por `define`) | não decodificada: NOP (inferido) | só em simulação faz `$stop`; com `__EBREAK__` faz trap para `stvec`, causa 3 | `sepc` (modo S) | SRET |
| FemtoRV32 Quark | multiciclo | **RV32I puro** + leitura de ciclos | escreve o contador de ciclos em `rd` | igual | sem CSRs | — |
| FemtoRV32 Gracilis | multiciclo | RV32IMC + CSRs mínimos + IRQ | tratada como **MRET** (o teste do imm está comentado) | idem | `mepc`/`mcause` só para interrupção | — |
| riscv-simple-sv (tilk) | mono/multi/pipeline | **RV32I puro** | sem caso para SYSTEM: sinais de controle `x` | igual | — | — |

Observações:

- **ECALL e EBREAK usam o mesmo caminho** em todos os que fazem trap; muda só o código em
  `mcause` (11 ou 3). Quem distingue de outro jeito usa o EBREAK para depuração: NEORV32, opcional,
  e basic_rv32s 46F.
- **`mepc` recebe o PC da própria ECALL/EBREAK** em todos que seguem a especificação. Quem soma 4
  é o tratador, em software. O basic_rv32s 46F é a exceção: soma no hardware, no MRET.
- **Validação do resto da codificação**: Kronos, Steel e Potato conferem `rs1 = rd = 0` e o imm
  inteiro, e qualquer outra codificação vira instrução ilegal (causa 2). PicoRV32 confere tudo
  menos o bit 20, por isso não distingue as duas.
- **Sem CSRs, as alternativas são**:
  - parar o núcleo (PicoRV32 sem IRQ, Wildcat);
  - convenção própria (PicoRV32 com `q0`–`q3`);
  - ignorar (NOP).
- **Monociclo com trap só aparece no Sodor 1-stage**, que delega tudo ao `CSRFile` do rocket-chip,
  e no basic_rv32s 46F, que usa FSM multiciclo. Nos dois o trap muda o PC no mesmo caminho do
  desvio: `PC_EXC` no Sodor.

## 5. Pendências deste levantamento

- PicoRV32 (conferido no código em 2026-12-11): no estado `cpu_state_ld_rs1`, a instrução vira
  IRQ 1 só se `ENABLE_IRQ && !irq_mask[irq_ebreak] && !irq_active`; senão vai para
  `cpu_state_trap`, que só faz `trap <= 1` e não muda de estado. O núcleo só sai de lá pelo
  `resetn`, que recomeça em `PROGADDR_RESET`. Instrução ilegal e acesso desalinhado levam ao
  mesmo estado.
- Sodor: causa, `mepc` e diferença ECALL/EBREAK estão no `CSRFile` do rocket-chip, não lido.
- Steel: o endereço `rafaelcalcada/steel-core` hoje serve o repositório **RVX** (arquivos
  `rvx_*`). O texto assume que é o mesmo projeto renomeado; não foi conferido o histórico.
- DarkRISCV: o `config.vh` padrão (quais `define` vêm ligados) não foi lido.
- basic_rv32s 46F: não simulado; a incompatibilidade de portas do `Trap_Controller` precisa ser
  confirmada elaborando o projeto.
