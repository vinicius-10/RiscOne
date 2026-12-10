# Barramento de resultados: operandos da ALU
Data: 2026-12-10 · Status: concluído (não integrado)

**Resultado (10/12):** o protótipo `lit_rb` deu WNS **−0,775 ns** contra +0,047 da base, com +118 LUTs. Não cumpriu o critério, então a fase 1 não foi executada e o RTL do projeto não mudou. Testes de sistema 4/4. Medições em `docs/TIMING.md` ("Rodada de 10/12/2026").

## Objetivo e critério de pronto

Hoje o `AUIPC` e o `JAL`/`JALR` passam pela ALU para calcular ou repassar valores que o datapath já tem prontos: `PC + imm` sai do somador do alvo de desvio e `PC + 4` sai do `search`. Levando os dois direto ao `write_back`, o mux A da ALU some e o mux B fica só com `rs2`/`imm`.

**Critério para entrar no projeto** (decisão do usuário em 10/12: aceita ganho de WNS mesmo do tamanho do ruído):
- testes de sistema passando;
- WNS na impl_6 **maior** que o da base (+0,047 ns), por qualquer diferença.

Se o WNS não subir, o RTL do projeto não muda; o resultado é registrado no `TIMING.md`.

**Expectativa honesta:**
- O pior caminho atual é o load (+0,047 ns), que esta mudança não ataca.
- O caminho do somador da ALU não aparece entre os 10 piores da base (folga acima de ~0,25 ns). O ganho mais provável é de **LUTs**; qualquer mudança no WNS virá principalmente do placement.
- Ideia vizinha já medida sem ganho: seletores A/B rasos (`lit_dsel`, `lit_ad`, `ac2s`). A diferença aqui é que o mux deixa de existir, em vez de só ter o seletor adiantado.

## Decisões (dúvida → escolha → motivo)

| Dúvida | Escolha | Motivo |
| :-- | :-- | :-- |
| Quais partes do barramento de resultados | Só os operandos (usuário) | Reorganizar o final do load já falhou 3 vezes (`load_regiao_fim`, `ac2w`, pC) |
| Critério para manter | WNS acima da base, mesmo dentro do ruído (usuário) | — |
| Fluxo de medição | Só a impl_6 (usuário): `place ExtraTimingOpt`, `phys_opt Explore`, `route NoTimingRelaxation` | — |
| Como codificar a fonte do write-back | `wb_sel_t` de 2 bits no `mem_pkg`, no lugar do `mem_to_reg` | Sem arquivo novo, então nada muda no `.xpr` nem nas listas dos scripts |
| Como montar o mux do write-back | `PC+4` × `PC+imm` primeiro (fontes que chegam cedo); depois ALU × memória × esse resultado | O mux final fica com 5 entradas (LUT5) e não ganha nível no caminho do load |
| Portas que ficam sem uso | Removidas (`control_alu_a`, 2º bit de `control_alu_b`, `execution.pc_next_i`) | Regra de simplicidade do projeto |
| pB2 junto | Não | Perdeu 0,47 ns nesta base |

## Arquitetura

```text
search.pc_next (PC+4) ───────────────────────────────┐
execution.pc_branch_o (PC+imm no AUIPC) ─────────────┤
rs1 ──────────────► ALU.a                            ├─► write_back ─► register_file
rs2 / imm ─(mux)──► ALU.b ─► alu_result ─────────────┤      ▲
data_memory.data_o ──────────────────────────────────┘      └── wb_sel
```

Correção do `AUIPC` pelo somador do alvo: fora do `JALR`, a base do somador é o PC, e o `branch_control` padrão é `OP_BCT`. O `& ~1` não altera nada, porque o PC é múltiplo de 4 e o imediato U tem os bits baixos zerados. O `branch_enable` fica 0, então o PC não é afetado.

## Interfaces

| Módulo | Porta | Dir | Largura/tipo | Mudança |
| :-- | :-- | :-- | :-- | :-- |
| `control_unit`, `decoder` | `execution_control_alu_a_o` | out | 1 | removida |
| `control_unit`, `decoder` | `execution_control_alu_b_o` | out | 2 → 1 | 0 = `rs2`, 1 = `imm` |
| `control_unit`, `decoder` | `write_back_mem_to_reg_o` → `write_back_sel_o` | out | `wb_sel_t` | fonte do write-back |
| `execution` | `control_alu_a`, `pc_next_i` | in | — | removidas |
| `execution` | `control_alu_b` | in | 2 → 1 | mux 2:1 |
| `write_back` | `mem_to_reg_i` → `wb_sel_i` | in | `wb_sel_t` | seletor |
| `write_back` | `pc_next_i` | in | XLEN | novo: `PC + 4` |
| `write_back` | `pc_target_i` | in | XLEN | novo: `execution.pc_branch_o` |

## Controle

Novo tipo no `mem_pkg`: `wb_sel_t` = `WB_ALU` (`00`), `WB_MEM` (`01`), `WB_PC4` (`10`), `WB_PCIMM` (`11`).

| Instrução | B | `alu_op_t` | `wb_sel` | Antes |
| :-- | :-- | :-- | :-- | :-- |
| R | `rs2` | conforme funct | `WB_ALU` | igual |
| I-ALU | `imm` | conforme funct | `WB_ALU` | igual |
| Load | `imm` | `OP_ADD` | `WB_MEM` | `mem_to_reg = 1` |
| Store / Branch | como hoje | como hoje | `WB_ALU` (não escreve) | igual |
| LUI | `imm` | `OP_PASS_B` | `WB_ALU` | igual |
| AUIPC | indiferente | padrão (`OP_ADD`) | `WB_PCIMM` | A = PC, B = imm, pela ALU |
| JAL / JALR | indiferente | padrão (`OP_ADD`) | `WB_PC4` | B = PC+4, `OP_PASS_B` |

`OP_PASS_B` continua existindo, usado só pelo `LUI`.

## Temporização

- Tudo continua combinacional; nenhum registrador novo.
- **ALU:** o mux A sai e o B vira 2:1. `rs1`, `rs2`, `imm`, o seletor e o `is_sub` passam a caber na LUT que alimenta a cadeia de carry (um nível a menos).
- **Write-back:** passa de 2 para 4 fontes. Risco: o Vivado hoje funde o último mux da ALU nessa LUT, e com mais entradas ele pode não conseguir.
- **Próximo PC:** `pc_branch` ganha 32 cargas novas (o `write_back`) e alimenta a IMEM de fanout alto. É o principal risco; a família tem +0,287 ns de folga na base e deve ser conferida.

## Verificação (testbench primeiro)

**Fase 0 (protótipo):** os testes de sistema são o critério funcional: `tb_core`, `tb_program`, `tb_autoteste`, `tb_netlist_program`. Os testes de módulo das portas alteradas falham por esperado.

**Fase 1 (integração, só se a fase 0 passar no critério):** adaptar os testes antes do RTL e confirmar que não elaboram pela porta nova:
- `tb_write_back`: as 4 fontes do `wb_sel`, com valores distintos em todas as entradas;
- `tb_execution`: sai o teste do `AUIPC` pela ALU e o de `PASS_B` com `PC+4`; entra a conferência de `pc_branch_o = PC + imm_U` com `branch_enable = 0` (e `branch_taken = 0`);
- `tb_control_unit` e `tb_decoder`: B e `wb_sel` de todas as instruções, com atenção a `AUIPC`, `JAL`, `JALR` e `JALR` inválido (não escreve);
- `tb_core` já executa `AUIPC`, `JAL` e `JALR` e confere o valor escrito;
- `run_tb.ps1` completo: 12/12 (ponto de partida: 12/12 em 10/12).

## Arquivos

| Arquivo | Mudança |
| :-- | :-- |
| `mem_pkg.sv` | `wb_sel_t` |
| `control_unit.sv` | sem o seletor A; B de 1 bit; `wb_sel` |
| `decoder.sv` | repasse das portas |
| `execution.sv` | sem o mux A e sem `pc_next_i`; B 2:1 |
| `write_back.sv` | mux de 4 fontes |
| `core.sv` | ligações novas |
| `sim_1/new/tb_write_back.sv`, `tb_execution.sv`, `tb_control_unit.sv`, `tb_decoder.sv` | conforme Verificação |

## Passos de execução (ordem)

1. **Fase 0:** cópia em `build/prototipos/lit_rb` (a partir de `lit_base`), RTL novo, testes de sistema.
2. Medir com a impl_6 e comparar com `lit_base`: WNS, LUTs, e folga e níveis das famílias (em especial próximo PC, load e ALU).
3. Registrar no `TIMING.md`. **Se o WNS não subir, parar aqui.**
4. **Fase 1:** testbenches primeiro, depois o RTL no projeto; `run_tb.ps1` completo.
5. Medir o RTL integrado com a impl_6 (cópia do projeto em `build/prototipos`).
6. Atualizar a documentação. Commit só quando o usuário pedir.

## Ações do usuário no Vivado

- Nenhum arquivo novo ou movido.
- Se a mudança entrar: rodar a impl_6 de novo e testar na placa.

## Documentação a atualizar

- `docs/ESPEC_RV32I.md`: §5.1 e §5.3 (sinais e matriz; `JAL`/`JALR` deixam de passar pela ALU), §7 (interfaces de `execution` e `write_back`), §8 (ligações).
- `docs/DOCUMENTACAO_PROJETO.md` e `README.md`: onde descreverem os muxes de operando e o write-back.
- `.claude/CLAUDE.md`: linhas da `execution` e do `write_back` na árvore.
- `docs/TIMING.md`: medições (nos dois desfechos).
- Skill `rv32i-programas`: não se aplica (o software não muda).

## Riscos e fora do escopo

- **Ruído:** o critério aceita ganhos do tamanho do ruído de placement (~0,5 ns) e usa um só fluxo. Um resultado positivo pequeno pode não se repetir com outra mudança no RTL ou no programa.
- **Próximo PC:** carga extra em `pc_branch` (ver Temporização).
- **Fora do escopo:** o seletor de write-back para o final do load; cópias do banco de registradores; o pB2; levar o `-PhysOptDirective` para o `scripts/synth.ps1` (mudaria o contrato com a extensão do VS Code).
