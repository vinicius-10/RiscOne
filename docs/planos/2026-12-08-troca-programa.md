# Trocar o programa sem refazer síntese e implementação (protótipos A, B e C)
Data: 2026-12-08 · Status: aprovado · Branch: `troca-programa`

## Objetivo e critério de pronto

Objetivo 1 das notas: o core funciona como um microcontrolador. Trocar o programa não refaz síntese nem
implementação, não usa um carregador pela UART e não exige outro cabo além do USB de hoje. O core não
pode mais ser podado conforme o programa.

Este plano cobre **só os protótipos e a decisão**. O mecanismo escolhido ganha depois um plano próprio
de implementação (testbench primeiro, documentação, placa).

**Pronto quando:**

- os protótipos A, B e C estiverem medidos com o `synth.ps1` (fluxo padrão e `-MaxEffort`, `-App placa`
  e `-App selftest`), com os resultados em `docs/TIMING.md`;
- o protótipo A tiver mostrado (ou descartado) que a troca do INIT funciona numa LUTRAM já roteada;
- houver uma tabela de decisão preenchida neste arquivo e a escolha do usuário registrada.

## Decisões (dúvida → escolha → motivo)

| Dúvida | Escolha | Motivo |
| :-- | :-- | :-- |
| Carregar o programa por UART | Descartado | Pedido do usuário ("sem outro cabo") |
| Quais mecanismos avaliar | A (LUTRAM + INIT no `.dcp`), B (BRAM + `updatemem`) e C (bootloader + flash QSPI, como no rvx) | Pedido do usuário depois da pesquisa (08/12) |
| Como manter a IMEM como memória | Medir antes: primeiro só atributos; se a síntese ainda transformar em ROM, porta de escrita por store | Pedido do usuário (07/12). A opção C precisa da porta de escrita de qualquer jeito |
| De onde vem o `.dcp` base | Fluxo em lote (`synth.ps1` salvando o checkpoint roteado em `build/synth/<tag>/`) | Reproduzível e independente do estado da GUI e do `.xpr` |
| Regra "sem BRAM" | **Exceção aprovada (08/12) para a memória de instruções**: a BRAM pode ser adotada na IMEM se o protótipo B ganhar. A DMEM continua sem BRAM | Memória do projeto (04/11), revista pelo usuário para este caso |
| Gravar na flash | Só entra na opção C (é o próprio mecanismo). Para A e B, a gravação do `.bit` na flash é um passo opcional no fim | Não muda o desenho do core |

## Arquitetura

### Passo comum: IMEM sem poda (P1)

As três opções exigem que a IMEM deixe de ser uma ROM misturada com a lógica.

- **P1a, só atributos:** `instruction_memory` com `(* ram_style = "distributed" *)` no array e
  `(* keep_hierarchy = "yes" *)` / `DONT_TOUCH` na instância. Conferir no netlist se vira LUTRAM
  (`RAM256X1S`/`RAM64M`) ou continua ROM em LUTs (`LUT6` com INIT, podada).
- **P1b, porta de escrita:** só se a P1a não segurar a LUTRAM. Stores numa janela própria gravam a IMEM.
  Proposta de janela: `0x2000_0000`, com a flag de região calculada na `execution` sem o carry, como o
  `addr_io`. A escrita usa o mesmo endereço e dado da DMEM (`rs1 + imm`, `rs2`). A palavra lida continua
  combinacional, endereçada pelo próximo PC.
- **Sinal de sucesso:** área e timing iguais (dentro do ruído) com `-App placa` e `-App selftest`.
  Hoje eles diferem porque a síntese poda o core conforme o programa.

```text
search
├── pc_reg, instr_reg           (sem mudança)
└── instruction_memory          ROM em LUTs -> LUTRAM 1024 x 32 (P1a) ou LUTRAM gravável (P1b)
                                 + porta de escrita (só P1b): imem_we, imem_waddr, imem_wdata vindos da execution/core
```

### Protótipo A: LUTRAM + troca do INIT no checkpoint roteado

1. `synth.ps1` ganha a opção `-SaveDcp`, que grava o `top_core_routed.dcp` em `build/synth/<tag>/`.
2. Novo `scripts/trocar_programa.tcl` (chamado por `scripts/trocar_programa.ps1 <app> -Base <tag>`):
   - `open_checkpoint` do `.dcp` base;
   - acha as células da IMEM (`get_cells -hier -filter {PRIMITIVE_GROUP == DMEM && NAME =~ *instr_mem*}`)
     e monta o INIT de cada uma a partir do `program_bytes.mem`. Faz o mesmo para a DMEM (`data.mem`) e
     para os 32 FFs do `instr_reg` (palavra 0);
   - modo `check`: confere se as células cobrem todos os bits e endereços, e falha se não cobrirem;
   - `write_bitstream` → `build/programa/<app>/top_core.bit`.
3. Validação em três níveis:
   - **Netlist:** `write_verilog -mode funcsim` do `.dcp` alterado e um `tb_program` rodando nesse
     netlist. O programa novo tem que terminar com `a0 = 0`.
   - **Base trocada:** gerar a base com o `selftest` e trocar para o `autoteste_placa`, e o contrário.
   - **Placa:** os dois programas funcionando (LEDs `0xA5A5` / display).
4. Sem a resposta da pesquisa: o `write_bitstream` aceita INIT alterado numa LUTRAM roteada sem
   roteamento incremental? Se ele exigir, testar `route_design -eco` (fluxo ECO do UG904) e medir o tempo.

### Protótipo B: BRAM + `updatemem`

- IMEM como `xpm_memory_sprom` (ou leitura síncrona inferida) de 1024 × 32. A saída registrada da BRAM
  substitui o `instr_reg` (o próximo PC continua sendo o endereço).
- `write_mem_info` gera o `.mmi`, e o `updatemem` troca o programa no `.bit`.
- A DMEM continua LUTRAM: a troca dela usa o script do protótipo A.
- Problema conhecido: o valor inicial da saída da BRAM (palavra 0) não é atualizado pelo `updatemem`.
  Medir o timing primeiro. Só vale seguir para a parte funcional se o WNS for aceitável.

### Protótipo C: bootloader fixo + programa na flash QSPI (ideia do rvx)

Proposta sem ROM nova nem mux no caminho do próximo PC:

- O bootloader (assembly, ~64 instruções) fica no **começo da IMEM**, vindo do bitstream como hoje.
  O reset e a configuração começam nele.
- Ele lê a flash por SPI feito em software (bit a bit) pelo MMIO livre:
  - `out3`: CS, MOSI e clock;
  - `in3`: MISO.

  O clock da flash sai pela primitiva `STARTUPE2` (`USRCCLKO`), porque na Nexys ele está num pino
  dedicado da configuração.
- Imagem na flash, depois do bitstream (ex.: `0x0040_0000`):
  - assinatura;
  - tamanho da `.text`;
  - tamanho da `.data`;
  - palavras da `.text`, gravadas na IMEM a partir de um endereço fixo (ex.: `0x100`) pela porta de
    escrita da P1b;
  - bytes da `.data`, gravados na DMEM.

  Depois disso o bootloader pula para `0x100`. Sem assinatura, roda o programa que veio no bitstream.
- Efeito colateral: o reset passa a recarregar a `.data`, o que hoje não acontece.
- Gravação: `write_cfgmem -format bin -loadbit {up 0 top_core.bit} -loaddata {up 0x400000 prog.bin}`
  e Hardware Manager → "Add Configuration Memory Device" (modelo da flash a conferir na placa), com o
  mesmo cabo USB. Jumper de modo em QSPI.
- Primeiro só a **medição** (P1b + `STARTUPE2` + MMIO usado). A parte funcional (bootloader, modelo de
  flash SPI em testbench, `build_sw.ps1` gerando a imagem) entra no plano de implementação, se C for a
  escolhida.

## Interfaces

Só os protótipos mexem nas portas. Proposta para a P1b/C, a confirmar no protótipo:

| Módulo | Porta | Dir | Largura/tipo | Descrição |
| :-- | :-- | :-- | :-- | :-- |
| `instruction_memory` | `clk` | in | 1 | Clock da escrita |
| `instruction_memory` | `we_i` | in | 1 | Escrita de uma palavra (store word na janela da IMEM) |
| `instruction_memory` | `waddr_i` | in | 32 | Endereço de byte da escrita |
| `instruction_memory` | `wdata_i` | in | 32 | Palavra escrita |
| `execution` | `execution_addr_imem_o` | out | 1 | Flag da janela da IMEM, sem esperar o carry |
| `top_core` | — | — | — | Instância da `STARTUPE2` e pinos da flash (só C) |

## Controle

Não se aplica: nenhuma instrução nova. Na P1b, a escrita da IMEM reaproveita `mem_write` do store,
filtrado pela flag da janela. Só stores de palavra (SW). Larguras menores na janela são ignoradas.

## Temporização

- **P1:** a IMEM continua combinacional, endereçada pelo próximo PC. Risco: fanout do próximo PC de ~181
  para ~512 LUTs e área maior. Comparar com o estado atual (`cmp_funct3_jalr`, +0,091 / +0,141 ns).
- **P1b:** a escrita é síncrona (como a DMEM) e não entra no caminho do próximo PC. A flag nova soma uma
  carga no caminho do endereço.
- **B:** a saída da BRAM tem clock-to-out de ~2 ns, contra ~0,5 ns do FF, e é o início de todos os
  caminhos. Esperado: perde os 100 MHz.
- **C:** igual à P1b, mais a lógica da `STARTUPE2`, que fica fora do caminho crítico.

## Verificação (testbench primeiro)

- Toda variante de RTL roda a suíte inteira (`run_tb.ps1`) antes de medir.
- P1a/P1b: um `tb_instruction_fetch` igual ao de hoje (leitura). Na P1b, um caso novo em `tb_core`:
  `SW` na janela da IMEM e execução da palavra gravada. Esse caso tem que falhar antes da porta existir.
- A: `tb_program` sobre o netlist `funcsim` do `.dcp` alterado (testbench novo, só para o protótipo).
- C (se escolhida): modelo de flash SPI no testbench e `tb_program` com a carga pela flash. Isso fica no
  plano de implementação.

## Arquivos

| Arquivo | Mudança |
| :-- | :-- |
| `sources_1/new/instruction_memory.sv` | P1a: atributos. P1b: porta de escrita |
| `sources_1/new/search.sv`, `execution.sv`, `core.sv` | P1b: ligar a escrita e a flag da janela |
| `sources_1/new/top_core.sv` | C: `STARTUPE2` e pinos da flash (só medição) |
| `scripts/synth.ps1` | Opção `-SaveDcp` |
| `scripts/trocar_programa.tcl`, `scripts/trocar_programa.ps1` | Novo (protótipo A) |
| XDC | C: pinos da flash. B/C: `CONFIG_MODE SPIx4`/`CONFIGRATE` se gravar na flash |
| `docs/TIMING.md` | Linhas de cada protótipo |
| este plano | Tabela de decisão |

Os protótipos que não forem escolhidos ficam em tags `exp/troca-*`, sem merge, como no DL3Rg.

## Passos de execução (ordem)

1. Medir a referência atual na branch (`synth.ps1 -Tag ref_troca -App placa` e `-App selftest`).
2. P1a: atributos e medição. Conferir no netlist se é LUTRAM e se a área não depende do programa.
3. P1b, só se a P1a falhar ou para a C: porta de escrita, teste no `tb_core` e medição.
4. A: `-SaveDcp`, `trocar_programa.tcl`, validação no netlist, depois a placa (usuário).
5. B: IMEM em BRAM, só medição. Parte funcional só se o timing permitir.
6. C: `STARTUPE2` + MMIO, só medição. Estimar o tamanho do bootloader.
7. Preencher a tabela de decisão e pedir a escolha ao usuário.

## Ações do usuário no Vivado

- Nenhuma na fase de protótipos: tudo roda pelo `synth.ps1` e pelos scripts, sem o `.xpr`.
- Teste na placa (A e, depois, a opção escolhida): programar o `.bit` gerado pelo script no Hardware
  Manager. Para a C, gravar o `.bin` na flash e mudar o jumper de modo.

## Documentação a atualizar

- Nesta fase: `docs/TIMING.md` e este plano.
- Depois da decisão (plano de implementação): `ESPEC_RV32I.md`, `DOCUMENTACAO_PROJETO.md`, `README.md`,
  `CLAUDE.md` (fluxo de troca de programa) e a skill `rv32i-programas` (mapa de memória, link em `0x100`
  na C, `build_sw.ps1`).

## Riscos e fora do escopo

- **A:** nenhuma fonte pública mostra a troca do INIT numa LUTRAM. O `write_bitstream` pode recusar
  o INIT alterado ou exigir o fluxo ECO.
- **IMEM sem poda:** mais LUTs e possível perda de margem nos 100 MHz. Se a perda for grande, a decisão
  volta para o usuário (memória "margem de timing futura").
- **Conflito com o DL3Rg:** a pré-decodificação depende do programa na síntese, o que é o contrário deste
  objetivo. O DL3Rg fica adiado.
- **C:** modelo exato da flash da Nexys A7 e comportamento do `USRCCLKO` logo depois da configuração
  (os primeiros ciclos são ignorados) a conferir.
- **Fora do escopo:** UART, interrupções, gravar a flash a partir do próprio core.

## Resultados dos protótipos (08/12)

Os três rodaram em paralelo, cada um no seu worktree e branch (sem merge):

- **A:** `worktree-agent-a1ddcef13decb38d9`
- **B:** `worktree-agent-ad7280dcf4fdb221c`
- **C:** `worktree-agent-a76d82c6d8d472236`

Números em `docs/TIMING.md` (linhas de 08/12). Referência: `ref_troca` = +0,091 / +0,141 ns, 1159 LUTs.

| | A: LUTRAM + INIT no `.dcp` | B: BRAM + `updatemem` | C: bootloader + flash |
| :-- | :-- | :-- | :-- |
| IMEM | LUTRAM gravável (P1b). A P1a, só com atributos, **não** impede a poda | BRAM (`xpm_memory_sprom`) | LUTRAM gravável (P1b) |
| WNS padrão / máximo | −0,745 / −0,476 ns | −2,645 / −0,763 ns | −0,472 / −0,025 ns |
| LUTs / FFs / BRAM | 1885 / 99 / 0 | 1045 / 67 / 1 | 1861 / 102 / 0 |
| Poda pelo programa | não | não | não |
| Trocar o programa | `trocar_programa.ps1`: ~40–45 s, sem rotear de novo | `updatemem`: ~10–14 s | gravar a flash (sem bitstream novo) |
| Validação | `.bit` trocado igual byte a byte ao implementado do zero; netlist `funcsim` com PASS | `.bit` trocado igual byte a byte ao implementado do zero | só simulação (`tb_bootloader` com modelo de flash) |
| DMEM (`.data`) | trocada junto | **não** (precisa do script do A) | copiada pelo bootloader (o reset também a restaura) |
| Primeira instrução | INIT dos FFs do `instr_reg` trocado | fixa no bitstream (`0x40000113`, hoje igual em todo programa) | bootloader fixo |
| Falta | teste na placa | teste na placa; timing | bootloader de verdade, `link.ld` em `0x100`, imagem, `write_cfgmem`, placa |

**Conclusões:**

- **Custo comum:** a IMEM sem poda custa, nas versões em LUTRAM, ~+700 LUTs e ~0,5–0,8 ns. O crítico passa a ser o próximo PC endereçando ~880 células de LUTRAM. A diferença entre o p1b e o protoC é ruído de placement entre duas implementações equivalentes.
- **B:** é a troca mais rápida, mas tem o pior timing e ainda precisa do script do A para a DMEM.
- **A e C usam o mesmo hardware (P1b):**
  - o C só soma `STARTUPE2`, os pinos da flash e o bootloader;
  - o script do A funciona em qualquer base com LUTRAM, inclusive na do C.
- **Pendente em todas:** recuperar os 100 MHz. Alavancas a medir:
  - IMEM com menos palavras (o `autoteste_placa` usa 389 das 1024; 512 palavras cortam metade da LUTRAM);
  - replicar o próximo PC por grupo de células;
  - a variante pB2 da rodada de 25/11.

**Placa (08/12):** o `.bit` do A com a base `selftest` (p1b_sel) trocada para `autoteste_placa` pelo `trocar_programa.ps1` passou na Nexys A7: LEDs `0xA5A5`. A implementação viola o timing (WNS −0,745 ns), então o teste vale para o fluxo de troca, não para a margem de timing.

**Decisão (08/12):** seguir com o **A** (IMEM LUTRAM gravável + `trocar_programa.ps1`). B descartado (timing; DMEM fora do `updatemem`). C fica para depois: usa o mesmo hardware do A e só acrescenta `STARTUPE2`, pinos da flash, bootloader, link em `0x100` e o gerador da imagem.

**Sem `keep_hierarchy` e `DONT_TOUCH` (09/12, branch `exp/sem-keep-hierarchy`):** só o `ram_style = "distributed"` na IMEM. Resultado: WNS −0,224 ns (TNS −1,594, 23 endpoints), contra −0,745 com os atributos; 1890 LUTs (876 LUTRAM), 0 BRAM; números idênticos com `selftest` e `autoteste_placa` (sem poda). Tirar só o `keep_hierarchy` não muda nada; o ganho vem de tirar também o `DONT_TOUCH`. O `trocar_programa.ps1` achou todas as células (176 IMEM, 32 DMEM, 32 FFs do `instr_reg`) na base `sem_atrib_base` (`selftest`) e trocou para `autoteste_placa`, `leds` e `autoteste_perifericos`: os três passaram na placa (LEDs `0xA5A5`; "End PASS" no `autoteste_perifericos`).

**Anotar para depois (09/12):** no Vivado 2025.2 o valor documentado de `KEEP_HIERARCHY` e de `DONT_TOUCH` passou a ser `TRUE`; o `"yes"` ainda é aceito como forma legada ([UG912, KEEP_HIERARCHY](https://docs.amd.com/r/2025.2-English/ug912-vivado-properties/KEEP_HIERARCHY)). Se os atributos ficarem no RTL, trocar `"yes"` por `"TRUE"`.
