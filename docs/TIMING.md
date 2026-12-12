# Log de timing e área

Alvo: `xc7a100tcsg324-1`, clock de 100 MHz (período 10 ns). Medições com `scripts/synth.ps1` (pós-roteamento, salvo indicação). Fluxo e regras na skill `.claude/skills/otimizar-timing`.

## Histórico

Sempre compare runs com o **mesmo programa** (coluna Programa): a síntese otimiza o core para o conteúdo da IMEM.

| Data | Tag | Programa | Mudança | WNS (ns) | Fmax est. (MHz) | LUTs | LUTRAM | FFs | BRAM | Conclusão |
| :-- | :-- | :-- | :-- | --: | --: | --: | --: | --: | --: | :-- |
| 2026-10-31 | GUI impl_1 | placa | estado inicial (run da GUI, referência) | -5,063 | ~66 | 13914 | 44 | 32839 | 0 | ver diagnóstico abaixo |
| 2026-10-31 | base_placa | placa | estado inicial (`synth.ps1`) | -5,409 | 64,9 | 13914 | 44 | 32839 | 0 | confirma a GUI; PC com só 3 FFs (programa de 5 instruções) |
| 2026-10-31 | base_selftest | selftest | estado inicial — **referência do processador** | -12,115 | 45,2 | 15204 | 44 | 32867 | 0 | caminho crítico PC → IMEM → … → register_file, 18 níveis, 85% roteamento |
| 2026-11-03 | dmem_lutram | selftest | `data_memory`: array 2-D de bytes → array 1-D de words de 32 bits com escrita por faixa de byte (`data.mem` montado no `initial`) | -7,391 | 57,5 | 1685 | 556 | 99 | 0 | **mantido.** RAM inferida como LUTRAM (512); FFs 32867 → 99, LUTs −89%; caminho crítico agora é o LW completo, 15 níveis, 81% roteamento |
| 2026-11-03 | antigo_placa | placa | RTL de `ff61b04` (antes de `a94a053` "melhoria de sinais internos"), medido num worktree | -4,735 | 67,9 | 13393 | 44 | 32839 | 0 | referência para o "≈ -4,6" lembrado pelo usuário |
| 2026-11-03 | antigo_selftest | selftest | RTL de `ff61b04` | -11,848 | 45,8 | 15561 | 44 | 32867 | 0 | igual a `base_selftest` (−12,1) dentro do ruído: `a94a053` não piorou o processador |
| 2026-11-03 | dmem_lutram_placa | placa | RTL atual com `dmem_lutram` | -0,834 | 92,3 | — | — | — | 0 | com o programa da placa fica a 0,8 ns de fechar 100 MHz |
| 2026-11-03 | base_completo | placa (`autoteste_placa`, 37 instruções) | programa da placa trocado pelo autoteste com todas as instruções — **nova referência** | -7,625 | 56,7 | 1684 | 556 | 99 | 0 | igual ao selftest dentro do ruído; a partir daqui `-App placa` = processador completo |
| 2026-11-03 | addr_dedicado | placa | somador dedicado `rs1 + imm` na `execution` (`mem_addr_o`) para o endereço da DMEM (plano `docs/planos/2026-11-03-somador-endereco-dmem.md`) | -4,207 | 70,4 | 1801 | 556 | 99 | 0 | **mantido** (+3,4 ns, +117 LUTs). Saíram do caminho a decodificação do seletor da ALU-B, o mux B e o mux da ALU |
| 2026-11-03 | base_mmio | placa | `b67af4a` (reset invertido no `top_core`) medido de novo num worktree | -4,207 | 70,4 | 1801 | 556 | 99 | 0 | idêntico a `addr_dedicado`: o fluxo é determinístico para a mesma entrada |
| 2026-11-03 | mmio_generico | placa | E/S genérica: 4 saídas + 4 entradas de 32 bits, saídas com leitura de volta (plano `docs/planos/2026-11-03-mmio-generico.md`) | -5,083 | 66,3 | 1798 | 556 | 195 | 0 | **−0,9 ns**: mesmo caminho (PC → IMEM → imm → somador → decodificação de região → RF), 21 níveis; lógica igual (3,9 ns), roteamento +1,2 ns. Os 128 FFs das saídas não podem ser podados porque são lidos de volta |
| 2026-11-03 | mmio_sem_leitura | placa | experimento (worktree): `mmio_generico` com leitura das saídas devolvendo 0 | -4,259 | 70,1 | 1674 | 556 | 67 | 0 | igual à base dentro do ruído: o custo de `mmio_generico` vem da leitura de volta das saídas de 32 bits |
| 2026-11-03 | mmio_somente_escrita | placa | versão final: E/S genérica com saídas somente escrita (mesma lógica do experimento; só muda a ordem dos itens do `case`) | -4,724 | 67,9 | 1676 | 556 | 67 | 0 | **mantido** (decisão do usuário): −125 LUTs e −32 FFs em relação à base. A diferença de 0,47 ns para `mmio_sem_leitura`, com netlist quase idêntico, é variação de placement: o ruído real para pequenas mudanças de netlist é de ~0,5 ns |
| 2026-11-04 | regiao_carry_sel | placa | flags de região (`addr[31:28] == 4`, `addr[31:12] == 0`) calculadas na `execution` sem esperar o carry: candidatos `rs1[31:12]` −1/0/+1 escolhidos por `imm[11]` e pelo carry do bit 11 (plano `docs/planos/2026-11-04-regiao-sem-carry.md`) | -3,656 | 73,2 | 1826 | 556 | 67 | 0 | **mantido** (+1,07 ns, +150 LUTs). A decodificação saiu do caminho crítico; agora empatam a leitura da LUTRAM e a ALU (ver diagnóstico abaixo) |
| 2026-11-04 | regiao_rasa_teto | placa | experimento (worktree, não mantido): decodificação mínima, MMIO = `addr[30]` e leitura da RAM sem checar `addr < 4 KiB` | -4,618 | 68,4 | 1727 | 556 | 68 | 0 | **pior que `regiao_carry_sel`**: o caminho crítico também é a leitura da LUTRAM (18 níveis, contra 16 na (a)). Simplificar o mapa não traz ganho adicional |
| 2026-11-04 | fanout_pc50 | placa | experimento (worktree, não mantido): `(* max_fanout = 50 *)` no `pc_reg` do `search` (os bits do PC alimentam ~190 LUTs da ROM cada) | -4,417 | 69,4 | 1769 | 556 | 95 | 0 | **pior** (−0,76 ns): a síntese replicou o PC (`pc_reg_reg[*]_rep`, +28 FFs), mas a ROM em LUTs continua espalhada e o placement piorou |
| 2026-11-04 | fanout_physopt | placa | só ferramenta: `phys_opt_design` entre place e route (`synth.ps1 -PhysOpt`), RTL de `regiao_carry_sel` | -3,430 | 74,5 | 1841 | 556 | 94 | 0 | +0,23 ns, **dentro do ruído**. Replicou 26 células do caminho crítico (estimativa +0,54 ns antes do roteamento). Não vale como ganho de RTL; pode ser ligado no fluxo da GUI como bônus |
| 2026-11-04 | alu_eq_direto | placa | `alu`: igualdade do `OP_CMP` como `a_i == b_i` em vez de `(a − b) == 0` (o OP_CMP deixa de forçar a subtração) | -3,470 | 74,2 | 1711 | 556 | 67 | 0 | **mantido**: WNS dentro do ruído, mas −115 LUTs, TNS −1495 → −1343 e o caminho da ALU de 22 níveis (8 CARRY4) saiu dos 10 piores. Agora todos os piores são o load |
| 2026-11-04 | alu_cmp_dedicado | placa | experimento (worktree): `alu_eq_direto` + SLT/SLTU por comparadores dedicados (`<`, `$signed <`) em vez do carry do somador | -3,900 | 71,9 | 1918 | 556 | 71 | 0 | **pior** (+207 LUTs, TNS −1696): o carry do somador já entrega SLT/SLTU de graça |
| 2026-11-04 | load_regiao_fim | placa | experimento: `data_memory` com seleção de byte/sinal aplicada à RAM e ao MMIO separadamente e região escolhida por último | -4,143 | 70,7 | 1705 | 556 | 67 | 0 | **pior**: a extensão de sinal ficou com 6 LUTs depois da RAM (eram 4). Revertido |
| 2026-11-04 | addr_fanout128 | placa | experimento: `(* max_fanout = 128 *)` no `word_addr` da `data_memory` | -3,942 | 71,7 | 1710 | 556 | 67 | 0 | **ignorado pela síntese** (a rede continua com fanout 518; o driver é CARRY4). Netlist igual a `alu_eq_direto` ±1 LUT: os 0,47 ns de diferença são ruído de placement. Revertido |
| 2026-11-04 | dir_synth_perf | placa | só ferramenta: `synth_design -directive PerformanceOptimized` (RTL de `alu_eq_direto`) | -3,470 | 74,2 | 1711 | 556 | 67 | 0 | sem efeito: netlist e resultado idênticos à base |
| 2026-11-04 | dir_explore | placa | só ferramenta: `place_design` e `route_design` com `-directive Explore` | -3,469 | 74,2 | 1709 | 556 | 67 | 0 | igual à base (5,4 min contra 3,3) |
| 2026-11-04 | dir_extratiming | placa | só ferramenta: `place_design -directive ExtraTimingOpt` | -3,827 | 72,3 | 1718 | 556 | 67 | 0 | pior. Conclusão da varredura: com este netlist o placer chega a ~−3,47 ns no melhor caso; as diretivas não ajudam |
| 2026-11-04 | imm_mem | placa | imediato dedicado ao endereço de load/store: `imm_gen.imm_mem_o` = `sext({instr[31:25], instr[5] ? instr[11:7] : instr[24:20]})`, usado no somador `mem_addr_o` e nas flags de região (plano `docs/planos/2026-11-04-imediato-endereco.md`) | -3,614 | 73,5 | 1741 | 556 | 67 | 0 | **revertido** (critério: não piorar nos dois placements). O imediato saiu do caminho; o novo crítico parte do `rs1`: ROM → endereço do register_file (fanout 34) → RAMD32 → somador → RAM |
| 2026-11-04 | imm_mem_explore | placa | o mesmo RTL com `place`/`route -directive Explore` | -3,626 | 73,4 | 1741 | 556 | 67 | 0 | confirma: ~0,15 ns pior que a base nos dois placements. O `rs1` chega ao somador junto com o imediato; encurtar só o imediato não rende |
| 2026-11-04 | retiming | placa | só ferramenta: `synth_design -retiming` (Tcl próprio no scratchpad, RTL de `alu_eq_direto`) | -3,470 | 74,2 | 1711 | 556 | 67 | 0 | sem efeito: nenhum registrador movido (netlist idêntico) |
| 2026-11-04 | esforco_maximo | placa | só ferramenta: `opt_design ExploreWithRemap`, `place Explore`, `phys_opt Explore`, `route Explore` e `phys_opt Explore` pós-route | -3,120 | 76,2 | 1772 | — | 124 | 0 | +0,35 ns. O `phys_opt` pós-route levou o mesmo placement de −3,402 para −3,120: ganho real de ferramenta, não ruído |
| 2026-11-04 | X1 (protótipo) | placa | RAM de dados com 256 palavras (1 KiB) só na instância da `data_memory` | -3,218 | 75,7 | 1333 | — | 67 | 0 | sozinho, +0,25 ns (ruído); −378 LUTs |
| 2026-11-04 | X2 (protótipo) | placa | comparador de desvio dedicado (`rs1 == rs2`, `<` com e sem sinal) no lugar de `alu_lsb` | -4,322 | 69,8 | 2012 | — | 76 | 0 | sozinho, pior (+301 LUTs) |
| 2026-11-04 | X5 (protótipo) | placa | registrador de instrução: a ROM é lida com o próximo PC e a instrução é guardada na mesma borda do PC | -2,159 | 82,2 | 1672 | — | 98 | 0 | +1,31 ns; limitado pelo próximo PC, que ainda espera a decodificação da ALU |
| 2026-11-04 | X3 (protótipo) | placa | X5 + X2 | -1,061 | 90,4 | 1721 | — | 98 | 0 | +2,41 ns |
| 2026-11-04 | X4 (protótipo) | placa | X5 + X2 + X1 | -0,337 | 96,7 | 1264 | — | 98 | 0 | +3,13 ns; todas as famílias entre −0,34 e −0,04 |
| 2026-11-04 | X4 + esforço máximo | placa | X4 com a estratégia de `esforco_maximo` | +0,095 | 101,0 | 1276 | — | 98 | 0 | **fecha 100 MHz** (WHS +0,086). Margem pequena; protótipo, não mantido |
| 2026-11-04 | X4 2 KiB (protótipo) | placa | X4 com a RAM de dados de 2 KiB (512 palavras) | -0,782 | 92,7 | 1462 | 300 | 98 | 0 | entre 1 KiB e 4 KiB; o pior caminho é o próximo PC |
| 2026-11-04 | X4 2 KiB + esforço máximo | placa | o mesmo com a estratégia de `esforco_maximo` | -0,660 | 93,8 | 1478 | — | 109 | 0 | não fecha; por isso a RAM ficou com 1 KiB (decisão do usuário) |
| 2026-11-04 | busca_sincrona | placa | RTL das 3 peças (plano `docs/planos/2026-11-04-busca-sincrona-100mhz.md`, commits `33ca0d7`, `a2eeef1`, `93f0599`), com o registrador da instrução **dentro** da `instruction_memory` (`rom_style = "distributed"` para não virar BRAM); programa reinstalado com pilha em `0x400` | -0,809 | 92,5 | 1305 | 172 | 99 | 0 | **substituído** por `ir_search`: ~40 LUTs a mais que o protótipo e pior que ele |
| 2026-11-04 | busca_sincrona_max | placa | o mesmo com `synth.ps1 -MaxEffort` | -0,468 | 95,5 | 1336 | 172 | 101 | 0 | não fecha (o protótipo, com o registrador no `search`, deu +0,095) |
| 2026-11-04 | ir_search | placa | registrador da instrução no `search` e ROM combinacional, como no protótipo (commit `bca8f53`) — **estado atual** | -0,228 | 97,8 | 1266 | 172 | 98 | 0 | **mantido**: 1 endpoint violando (TNS −0,228). Pior caminho: laço do próximo PC, 12 níveis, 74% rota |
| 2026-11-04 | ir_search_max | placa | o mesmo com `synth.ps1 -MaxEffort` | +0,008 | 100,1 | 1272 | 172 | 98 | 0 | **fecha 100 MHz** (WHS +0,353). O route terminou em −0,139 e o `phys_opt` pós-route levou a +0,008. Margem mínima |
| 2026-11-04 | E2 (experimento) | placa | `(* max_fanout = 20 *)` no registrador da instrução (`search`), para encurtar a rota instrução → endereço do RF (fanout 69) | -0,695 | 93,5 | 1313 | 172 | 132 | 0 | **pior** nos dois fluxos (máximo −0,382): +34 FFs replicados e placement pior, como a replicação do PC (`fanout_pc50`) |
| 2026-11-04 | E4 (experimento) | placa | `(* max_fanout = 48 *)` no próximo PC (`pc_sel`, fanout 181 na ROM) | -0,160 | 98,4 | 1270 | 172 | 99 | 0 | ruído no padrão e **pior** no máximo (−0,178). Revertido |
| 2026-11-04 | E3 (experimento) | placa | decisão de desvio mais rasa: um comparador "menor" (com sinal = sem sinal com o bit 31 invertido) e a decisão separada em "o que fazer se verdadeiro / se falso" | -0,234 | 97,7 | 1250 | 172 | 98 | 0 | igual no padrão e **pior** no máximo (−0,242); −16 LUTs. Revertido |
| 2026-11-04 | P1 (protótipo) | placa | duas ROMs: lê PC+4 e o destino em paralelo e a decisão do desvio só escolhe a palavra | -0,390 | 96,2 | 1517 | 172 | 98 | 0 | o próximo PC sai do topo, mas a escrita do RF (AUIPC/JAL, load) piora com o design maior; máximo +0,032 (ruído). Não mantido |
| 2026-11-21 | base_familias / _max | placa | RTL de `ir_search` com o relatório por família (`scripts/familias.tcl`) | -0,228 / +0,008 | 97,8 / 100,1 | 1266 / 1272 | 172 | 98 | 0 | repete `ir_search` exatamente; famílias na seção "Rodada de 21/11" |
| 2026-11-21 | A, ac, ad, acd, ac2, ac2r, ac2m, ac2w, ac2s (protótipos) | placa | cópias fora do repositório (plano `docs/planos/2026-11-21-margem-100mhz.md`) | ver seção "Rodada de 21/11" | | | | | | melhor: ac2 (+0,091 / +0,141, 1159 LUTs) |
| 2026-11-21 | x0_fisico / _max | placa | `register_file`: x0 no array (nasce 0, nunca escrito), leitura sem o mux de zero | -0,213 / +0,053 | 97,9 / 100,5 | 1162 / 1189 | 172 | 98 | 0 | **mantido**: −104 LUTs; no máximo todas as famílias iguais ou melhores. No padrão a família "RF sem RAM" cai 0,47 ns (caminho 82% rota) |
| 2026-11-21 | cmp_funct3 / _max | placa | `execution`: comparador de desvio em cadeia única com o modo pelo `funct3` (porta `funct3_i`), decisão "toma se verdadeiro / se falso" e base do alvo sem `enable` | -0,256 / +0,050 | 97,5 / 100,5 | 1161 / 1163 | 172 | 98 | 0 | próximo PC melhora nos dois fluxos (+0,042 / +0,148); o pior passa a ser a flag de região → load → RF (−0,256 no padrão). Pior que o protótipo ac2, que só difere numa linha do `control_unit` (ver seção) |
| 2026-11-21 | cmp_funct3_jalr / _max | placa | o mesmo + `control_unit`: JALR emite `OP_BIR` sem olhar o `funct3` (o enable continua estrito) — **estado atual** | **+0,091 / +0,141** | 100,9 / 101,4 | 1159 / 1176 | 172 | 98 | 0 | **mantido** (decisão do usuário): **fecha 100 MHz nos dois fluxos**, idêntico ao protótipo ac2. A linha só muda o netlist o bastante para outro placement (a estrutura é a mesma de `cmp_funct3`) |
| 2026-11-24 | core_unico, core_plano, plano_a1..a4 (experimentos) | placa | o core inteiro num só módulo: em blocos `if (1)`, num só escopo, e com as seções reordenadas (tags `exp/core_unico`, `exp/core_plano`, `exp/core_plano_a1`..`a4`) | −0,143 / −0,224 | 98,6 / 97,8 | 1211 / 1198 | 172 | 99 | 0 | **pior** que o hierárquico; a ordem do código não muda nada. Ver seção "Experimentos de hierarquia" |
| 2026-11-24 | DL3Rg (protótipo, **clock de 9 ns**) | placa | pré-decodificação na ROM + duas leituras da ROM + load reestruturado (tag `exp/dl3rg`) | +0,136 / +0,157 | 112,8 / 113,1 | 1596 / 1668 | 172 | 122 | 0 | ~113 MHz com +34% de LUTs; plano adiado em 25/11. Ver seção "Protótipo DL3Rg" |
| 2026-11-25 | hier_selftest / _max | selftest | estado atual (`cmp_funct3_jalr`) com o programa selftest | −0,070 / +0,211 | 99,3 / 102,2 | 1156 / 1154 | 172 | 98 | 0 | referência para as variantes divididas |
| 2026-11-25 | div_v1..div_v7 (experimentos) | selftest / placa | módulos divididos em submódulos (tags `exp/hier_div_v1`..`v7`) | −0,293 a +0,049 | | 1150–1227 | 172 | 98 | 0 | só a ALU dividida muda a lógica (pior). O resto fica no ruído e não fica melhor de forma consistente. Ver seção "Experimentos de hierarquia" |
| 2026-11-25 | pA, pB, pC, pB2 (protótipos) | placa | ideias tiradas dos artigos (cópias fora do repositório; pB2 na tag `exp/pB2`) | ver seção "Rodada de 25/11" | | | | | | melhor: **pB2** (+0,353 / +0,158, 1040 LUTs) |
| 2026-12-08 | ref_troca / _sel / _max | placa / selftest | estado atual (`main` `566ec47`), referência do plano `docs/planos/2026-12-08-troca-programa.md` | +0,091 / −0,070 / +0,141 | 100,9 / 99,3 | 1159 / 1156 / 1176 | 172 | 98 | 0 | igual ao `cmp_funct3_jalr`: a mudança de programa sozinha move o WNS em ~0,16 ns (poda) |
| 2026-12-08 | p1a / p1a_sel (protótipo) | placa / selftest | IMEM só com atributos (`ram_style = "distributed"`, `keep_hierarchy`, `DONT_TOUCH`) | −0,545 / −0,097 | 94,8 / 99,0 | 1220 / 1217 | 172 | 99 | 0 | **não segura**: a síntese ainda faz ROM em LUTs e poda conforme o programa |
| 2026-12-08 | p1b / p1b_sel / p1b_max (protótipo A) | placa / selftest | IMEM LUTRAM 1024×32 gravável por SW na janela `0x2000_0000` (branch `worktree-agent-a1ddcef13decb38d9`) | −0,745 / −0,745 / −0,476 | 93,1 / 95,5 | 1885 / 1885 / 1900 | 876 | 99 | 0 | sem poda (dois programas idênticos). Crítico: `instr_reg` → RF → comparador → próximo PC → RAMD64E (fanout ~880) → `instr_reg` |
| 2026-12-08 | protoB / _sel / _max (protótipo B) | placa / selftest | IMEM em BRAM (`xpm_memory_sprom`, saída registrada no lugar do `instr_reg`; branch `worktree-agent-ad7280dcf4fdb221c`) | −2,645 / −2,645 / −0,763 | 79,1 / 92,9 | 1045 / 1045 / 1066 | 172 | 67 | 1 | sem poda; clock-to-out da BRAM 2,45 ns no início de todos os caminhos |
| 2026-12-10 | lit_base | placa | estado atual (`main` `8d304c2`, IMEM LUTRAM gravável) com a estratégia da impl_6 da GUI (`Performance_ExtraTimingOpt`) | +0,047 | 100,5 | 1875 | 876 | 99 | 0 | reproduz o run impl_6 da GUI (+0,047). Nova referência da rodada de 10/12 |
| 2026-12-10 | lit_pA, lit_pB, lit_pB2, lit_pC (protótipos) | placa | pA/pB/pB2/pC refeitos sobre `lit_base`, estratégia da impl_6 | −0,225 a −0,597 | | 1777–1875 | 876 | 99–112 | 0 | **todos piores**; ver seção "Rodada de 10/12/2026" |
| 2026-12-10 | lit_dsel, lit_dsub, lit_pB2sub, lit_ad, lit_waddr (protótipos) | placa | decodificação rasa e somador próprio para a escrita da IMEM, estratégia da impl_6 | −0,743 a +0,046 | | 1842–1935 | 876 | 99–111 | 0 | **nenhum ganha**; o melhor (`lit_ad`) empata com a base. Ver "Rodada de 10/12/2026" |
| 2026-12-10 | lit_rb (protótipo) | placa | barramento de resultados: `AUIPC` pelo somador do alvo, `PC+4` direto no write-back, sem o mux A da ALU (plano `docs/planos/2026-12-10-barramento-resultados.md`) | −0,775 | 92,8 | 1993 | 876 | 108 | 0 | **não entra**: −0,82 ns e +118 LUTs contra `lit_base` |
| 2026-12-10 | lit_rf2 (protótipo) | placa | duas cópias do banco de registradores (ALU/dado do store × comparador/endereço/`JALR`), estratégia da impl_6 | +0,008 | 100,1 | 1942 | 920 | 99 | 0 | **não entra**: empata com `lit_base` e gasta +67 LUTs |
| 2026-12-08 | protoC / _sel / _max (protótipo C) | placa / selftest | IMEM LUTRAM gravável (outra implementação da P1b) + `STARTUPE2` + flash QSPI no `out3`/`in3` (branch `worktree-agent-a76d82c6d8d472236`) | −0,472 / −0,472 / −0,025 | 95,5 / 99,8 | 1861 / 1861 / 1902 | 876 | 102 | 0 | sem poda; mesmo crítico da P1b. A diferença para o p1b (~0,27 ns) é de placement entre duas implementações equivalentes |
| 2026-12-11 | base_parada | placa | referência antes da parada por ECALL/EBREAK (`pc_write` constante 1) | -0,224 | 97,8 | 1890 | 876 | 99 | 0 | `proximo_pc` −0,174 ns, 11 níveis, lógica 2,387 ns |
| 2026-12-11 | parada | placa | ECALL/EBREAK param o núcleo (`pc_write = 0` no `OPCODE_SYSTEM`) + `display_hex` e LED16 no `top_core` (plano `docs/planos/2026-12-11-ecall-ebreak-parada.md`) | -0,618 | 94,2 | 1928 | 876 | 134 | 0 | −0,39 ns, TNS −1,6 → −11,0. O mux do `pc_write` não ganhou nível: o `pc_sel` continua em 2 LUTs antes da IMEM (LUT4 → LUT6). O `proximo_pc` (12 níveis, lógica 2,694) pega outro bit, com 1 CARRY4 a mais, e as famílias do RF, que a mudança não toca, também pioraram (−0,04 → −0,59): placement. +35 FFs/+38 LUTs são do `display_hex` |
| 2026-12-12 | base_trap / _max | placa (`autoteste_placa` de 08/12, sem `ecall`) | estado atual (`main` `86ae859`, com a parada), `synth.ps1` | -0,618 / -0,296 | 94,2 / 97,1 | 1928 / 1932 | 876 | 134 / 139 | 0 | base da rodada de 12/12 |
| 2026-12-12 | pblk400b | placa (`autoteste_placa` de 08/12, sem `ecall`) | Pblock rígido `SLICE_X4Y100:SLICE_X39Y149` no XDC do projeto | +0,125 | 101,3 | 1907 | 876 | 134 | 0 | **aplicado**; fecha 100 MHz no fluxo padrão (ver "Pblock aplicado ao XDC") |
| 2026-12-12 | pblk / _max (protótipo) | placa (`autoteste_placa` de 08/12, sem `ecall`) | o mesmo RTL + Pblock rígido `SLICE_X0Y105:SLICE_X35Y144` numa cópia do XDC | -0,113 / -0,079 | 98,9 / 99,2 | 1928 / 1951 | 876 | 134 / 135 | 0 | melhora em média, mas depende da posição; não é o retângulo aplicado |

**Ruído de placement (03/11/2026):** o fluxo é determinístico para a mesma entrada (`base_mmio` = `addr_dedicado`), mas netlists quase iguais (`mmio_sem_leitura` × `mmio_somente_escrita`, 2 LUTs de diferença) deram WNS 0,47 ns diferentes. Diferenças de WNS abaixo de ~0,5 ns não provam melhora ou piora de RTL.

**Conclusão da comparação com `a94a053`:** a diferença entre o "≈ -4,6 ns" e o "-12,1 ns" vem do **programa** (placa × selftest), não do commit. Com o mesmo programa, `ff61b04` × `a94a053` dá −11,8 × −12,1 (selftest) e −4,7 × −5,4 (placa): ambas dentro da variação de placement de um design dominado pela RAM em FFs. Não foi revertido (`a94a053` traz decodificação estrita e escrita por faixa de byte no MMIO, que são funcionais).

## Rodada de 12/12/2026 (Pblock e pré-roteamento das redes críticas)

Testes 2 e 3b da seção 9 de [REFERENCIAS_ARTIGOS.md](REFERENCIAS_ARTIGOS.md), sobre o RTL da `main` `86ae859`, programa placa (`autoteste_placa` de 08/12, anterior à troca do fim do programa por `ecall`). O RTL não mudou. Protótipos em `build/prototipos/pblock/` (fora do git): uma síntese única (`synth.dcp`) e implementações a partir dela. Fluxos: padrão (`def`), o da `impl_6` da GUI (`f6`) e esforço máximo (`max`). O `def` repete o `synth.ps1` exatamente (-0,618); o `max` não (-0,519 contra -0,296 com o mesmo RTL).

**Base sem Pblock:** `def` -0,618, `f6` -0,274, `max` -0,519 ns. O core sozinho já fica numa região de clock (X0Y2), com ~527 slices, 255 SLICEM.

**Cuidado:** no Vivado 2025.2 o `create_pblock` já cria com `IS_SOFT = 1` (conferido antes do `place_design`) e o posicionador o trata como sugestão (356 de 2621 células fora num teste). Sem `set_property IS_SOFT FALSE` o teste não vale.

**Tamanho do Pblock rígido** (WNS em ns, 0 células fora em todos):

| Retângulo | SLICEM | `def` | `f6` | `max` |
| :-- | --: | --: | --: | --: |
| `X8Y100:X35Y149` | 300 | -0,511 | -0,371 | -0,585 |
| `X0Y105:X35Y144` | 320 | -0,113 | -0,035 | -0,131 |
| `X0Y100:X35Y149` | 400 | -0,306 | -0,250 | -0,068 |
| `X2Y100:X37Y149` | 400 | -0,342 | -0,051 | -0,099 |
| `X4Y100:X39Y149` | 400 | +0,125 | -0,109 | -0,155 |
| `X0Y100:X51Y149` | 600 | -0,558 | -0,194 | -0,200 |

**Comparação pareada** (mesma diretiva de `place_design` com e sem Pblock; depois `phys_opt Explore` e `route NoTimingRelaxation`). `q1`–`q3` são o retângulo de 320 deslocado (`X0Y102:X35Y141`, `X0Y109:X35Y148`, `X2Y105:X37Y144`):

| Diretiva | sem | 320 | q1 | q2 | q3 |
| :-- | --: | --: | --: | --: | --: |
| `Default` | -0,537 | +0,041 | -0,180 | -0,166 | -0,559 |
| `Explore` | -0,391 | +0,034 | -0,206 | -0,143 | -0,240 |
| `ExtraTimingOpt` | -0,274 | -0,035 | -0,473 | -0,437 | -0,242 |
| `ExtraNetDelay_high` | -0,106 | +0,096 | -0,087 | -0,190 | -0,199 |
| `ExtraNetDelay_low` | -0,509 | -0,377 | -0,075 | -0,289 | -0,303 |
| `ExtraPostPlacementOpt` | -0,358 | +0,020 | -0,289 | -0,080 | -0,216 |
| `AltSpreadLogic_low` | -0,549 | -0,272 | -0,044 | -0,336 | -0,130 |
| `AltSpreadLogic_medium` | -0,207 | -0,116 | -0,330 | -0,341 | -0,166 |
| **média** | **-0,366** | **-0,076** | **-0,210** | **-0,248** | **-0,257** |
| melhora sobre "sem" | | 8/8 | 6/8 | 5/8 | 6/8 |
| fecham 100 MHz | 0/8 | 4/8 | 0/8 | 0/8 | 0/8 |

- Com o retângulo de 400 SLICEM (`X0Y100:X35Y149`), a média pareada foi -0,249 ns, melhor que "sem" em 6 de 8 diretivas e sem fechar nenhuma (tabela completa abaixo).
- O retângulo `X0Y105:X35Y144` ganha +0,29 ns em média, mas foi escolhido entre seis por ser o melhor, e deslocado o ganho cai para 0,11–0,16 ns. O ganho atribuível a "um Pblock de ~320 SLICEM" é da ordem de 0,15 ns, menor que o ruído de um run.
- Grande demais (600 SLICEM) não muda nada; apertado demais (300 SLICEM para 255 usados) não ajudou.
- **Aplicado ao XDC** com o retângulo `X4Y100:X39Y149`, o de maior WNS (ver "Pblock aplicado ao XDC", abaixo). Linhas (no teste da tabela acima, com `X0Y105:X35Y144`):

```tcl
create_pblock pb_core
add_cells_to_pblock [get_pblocks pb_core] [get_cells core_inst]
resize_pblock [get_pblocks pb_core] -add {SLICE_X0Y105:SLICE_X35Y144}
set_property IS_SOFT FALSE [get_pblocks pb_core]
```

**Pré-roteamento das redes críticas** (BRISKI, listagem 3: desfaz a rota, roteia primeiro as redes dos N piores caminhos com `-auto_delay`, depois o resto com `AggressiveExplore -preserve -tns_cleanup`), sobre os três runs da base:

| N caminhos | `def` | `f6` | `max` |
| --: | --: | --: | --: |
| 0 (base) | -0,618 | -0,274 | -0,519 |
| 20 | -0,774 | -0,347 | -0,266 |
| 50 | -0,536 | -0,263 | -0,660 |
| 200 | -0,511 | -0,447 | -0,530 |

Sem ganho consistente: **não usar.**

### Pblock aplicado ao XDC (12/12/2026)

Objetivo da rodada (decisão do usuário): **fechar 100 MHz neste projeto**. Os artigos servem de guia e de direção, não são o que está sendo validado. Por isso entrou no XDC a combinação de maior WNS (`hp400b_def`), mesmo sem o ganho médio estar acima do ruído:

```tcl
create_pblock pb_core
add_cells_to_pblock [get_pblocks pb_core] [get_cells core_inst]
resize_pblock [get_pblocks pb_core] -add {SLICE_X4Y100:SLICE_X39Y149}
set_property IS_SOFT FALSE [get_pblocks pb_core]
```

Com o XDC do repositório, o `synth.ps1 -Tag pblk400b -App placa` deu **+0,125 ns** (TNS 0, 101,3 MHz, 0 CRITICAL WARNINGs), contra -0,618 ns sem o Pblock.

A partir da síntese da GUI (`synth_1`) com o mesmo XDC, reproduzido em batch (0 células fora em todos):

| Configuração | Equivale a | WNS (ns) | TNS (ns) | falhas |
| :-- | :-- | --: | --: | --: |
| `opt`, `place`, `route` | `impl_1` (padrões) **sem** `phys_opt_design` | **+0,125** | 0 | 0 |
| `maior_esforco` | run `maior_esforco` | **+0,023** | 0 | 0 |
| `opt`, `place`, `phys_opt`, `route` | `impl_1` (padrões) | -0,008 | -0,008 | 1 |
| `Explore` em tudo | `impl_13` | -0,029 | -0,029 | 1 |
| `ExtraNetDelay_high` | - | -0,031 | -0,043 | 2 |
| `ExtraTimingOpt` | `impl_6` (run ativo em 12/12) | -0,109 | -0,147 | 4 |
| `SSI_HighUtilSLRs` | `impl_8` | -0,286 | -2,782 | 24 |
| `ExtraNetDelay_low` | `impl_7` | -0,401 | -3,651 | 28 |

- **Na GUI:** rodar o `maior_esforco`, ou o `impl_1` com o `Post-Place Phys Opt Design` desmarcado. O `impl_6` não fecha com este Pblock.
- A partir daqui o `synth.ps1` mede **com o Pblock**: não comparar direto com as linhas anteriores do histórico.
- Se o RTL ou o programa instalado mudar, conferir o WNS de novo; o retângulo pode precisar ser trocado.

### Detalhes: como foi medido

- **RTL:** o da `main` `86ae859` (sem mudança). **Programa:** `sources_1/imports/new/*.mem` de 08/12 (`autoteste_placa`, `_halt` ainda com `j` para si mesmo).
- **Síntese única:** `synth_design -top top_core -part xc7a100tcsg324-1` com o XDC do projeto, gravada em `synth.dcp`; todas as implementações partem dela. `general.maxThreads 8`, de 5 a 6 runs em paralelo.
- **Fluxos:**
  - `def`: `opt_design`; `place_design`; `route_design`.
  - `f6` (= `impl_6` da GUI): `opt_design`; `place_design -directive ExtraTimingOpt`; `phys_opt_design -directive Explore`; `route_design -directive NoTimingRelaxation`.
  - `max` (= `synth.ps1 -MaxEffort`): `opt_design -directive ExploreWithRemap`; `place_design -directive Explore`; `phys_opt_design -directive Explore`; `route_design -directive Explore`; `phys_opt_design -directive Explore`.
  - Pareado (`par_*`): `opt_design`; `place_design -directive <diretiva>`; `phys_opt_design -directive Explore`; `route_design -directive NoTimingRelaxation`.
- **Conferência dos fluxos:** `def` deu -0,618 ns, igual ao `synth.ps1` (`base_trap`). `f6` deu -0,274 ns, TNS -1,779 e 18 falhas, **idêntico** ao `impl_6` da GUI. `max` deu -0,519 ns contra -0,296 ns do `synth.ps1 -MaxEffort` com o mesmo RTL.
- **Pblock:** `create_pblock pb_core`; `add_cells_to_pblock` com `core_inst`; `resize_pblock -add <retângulo>`. Flexível = `IS_SOFT 1` (padrão do Vivado 2025.2); rígido = `set_property IS_SOFT FALSE`.
- **Colunas:** WNS, TNS e folgas em ns; "níveis" e "rota PC" são do pior caminho `proximo_pc`; "slices" e "SLICEM" são os ocupados pelo `core_inst`.
- **Arquivos** (em `build/prototipos/pblock/`, fora do git, apagáveis): `synth.tcl`, `impl.tcl`, `preroute.tcl`, `relatorios.tcl`, `rodar.ps1`, `variantes*.ps1`, `proj/` (cópia com o Pblock no XDC, para o `synth.ps1`) e uma pasta por run com `timing.rpt`, `familias_det.txt` e `routed.dcp`.

### Base sem Pblock (famílias)

| Run | WNS | TNS | falhas | `proximo_pc` | níveis | rota PC | RF via DMEM | RF sem DMEM | store | MMIO | slices | SLICEM |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `base_def` | -0,618 | -11,011 | 56 | -0,618 | 12 | 7,632 | -0,485 | -0,589 | 0,384 | 1,199 | 527 | 255 |
| `base_f6` | -0,274 | -1,779 | 18 | -0,232 | 11 | 7,395 | -0,274 | -0,027 | 0,296 | 1,255 | 546 | 258 |
| `base_max` | -0,519 | -17,129 | 79 | -0,519 | 10 | 7,720 | -0,513 | -0,326 | 0,317 | 1,159 | 527 | 260 |

### Folga do Pblock contra a recomendação do artigo

Lamprecht (2012) recomenda sobra de pelo menos 20%, de preferência 30–50%, em LUTs e SLICEM. O recurso apertado aqui é o SLICEM: o core ocupa ~255 (237 a 265 conforme o run), com 876 LUTRAM e 1928 LUTs no total.

| SLICEM no retângulo | Sobra sobre 255 (livre) | SLICEM acima de 255 | LUT-RAM usada (876 / 4 por SLICEM) | Atende ao mínimo de 20% livre |
| --: | --: | --: | --: | :-- |
| 300 | 15% | +18% | 73% | não |
| 320 | 20% | +25% | 68% | sim, no limite |
| 400 | 36% | +57% | 55% | sim (faixa ideal) |
| 600 | 57% | +135% | 37% | sim, com sobra |

### Pblock flexível (18 runs)

`IS_SOFT` ficou no padrão (1): o posicionador pode deixar células fora. No único run conferido (`p300_def`), 356 de 2621 células ficaram fora; a caixa ocupada de outros runs também passa do retângulo. Como o fluxo é determinístico, um run destes que fecha continua valendo como receita de bitstream, mas não mede o efeito do retângulo.

| Run | Retângulo | WNS | TNS | falhas | `proximo_pc` | níveis | rota PC | RF via DMEM | RF sem DMEM | store | MMIO | slices | SLICEM |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `p300_def` | `X8Y100:X35Y149` | -0,162 | -0,790 | 13 | -0,162 | 12 | 7,177 | -0,076 | 0,189 | 0,350 | 1,753 | 529 | 237 |
| `p300_f6` | `X8Y100:X35Y149` | -0,248 | -0,665 | 5 | -0,248 | 9 | 7,648 | -0,106 | 0,008 | 0,959 | 1,263 | 548 | 228 |
| `p300_max` | `X8Y100:X35Y149` | -0,119 | -0,804 | 10 | -0,119 | 12 | 7,264 | 0,184 | -0,105 | 0,830 | 0,789 | 549 | 248 |
| `p320_def` | `X0Y105:X35Y144` | +0,006 | 0,000 | 0 | 0,006 | 12 | 7,222 | 0,020 | 0,149 | 0,728 | 1,929 | 543 | 254 |
| `p320_f6` | `X0Y105:X35Y144` | -0,279 | -1,748 | 16 | -0,279 | 9 | 7,721 | -0,219 | -0,175 | 0,554 | 1,776 | 546 | 242 |
| `p320_max` | `X0Y105:X35Y144` | -0,183 | -1,739 | 22 | -0,183 | 10 | 7,818 | -0,084 | 0,122 | 0,866 | 1,662 | 546 | 252 |
| `p400_def` | `X0Y100:X35Y149` | -0,345 | -4,508 | 33 | -0,345 | 12 | 7,553 | -0,101 | -0,319 | 0,288 | 1,238 | 538 | 251 |
| `p400_f6` | `X0Y100:X35Y149` | -0,467 | -8,879 | 53 | -0,467 | 9 | 7,935 | -0,385 | -0,173 | 0,717 | 2,060 | 560 | 265 |
| `p400_max` | `X0Y100:X35Y149` | +0,030 | 0,000 | 0 | 0,030 | 12 | 6,935 | 0,047 | 0,059 | 0,592 | 2,246 | 526 | 251 |
| `p400a_def` | `X2Y100:X37Y149` | -0,079 | -0,201 | 5 | -0,046 | 9 | 7,423 | -0,079 | -0,035 | 0,500 | 1,408 | 524 | 255 |
| `p400a_f6` | `X2Y100:X37Y149` | -0,283 | -2,859 | 29 | -0,262 | 12 | 7,279 | -0,056 | -0,283 | 0,357 | 1,498 | 557 | 256 |
| `p400a_max` | `X2Y100:X37Y149` | +0,000 | 0,000 | 0 | 0,000 | 9 | 7,190 | 0,050 | 0,018 | 0,912 | 1,314 | 554 | 249 |
| `p400b_def` | `X4Y100:X39Y149` | -0,333 | -4,612 | 39 | -0,205 | 12 | 7,278 | -0,333 | -0,026 | 0,319 | 0,721 | 543 | 246 |
| `p400b_f6` | `X4Y100:X39Y149` | -0,253 | -0,628 | 8 | -0,037 | 12 | 7,597 | -0,124 | -0,253 | 0,757 | 1,750 | 548 | 244 |
| `p400b_max` | `X4Y100:X39Y149` | -0,444 | -8,599 | 48 | -0,444 | 8 | 7,978 | 0,571 | -0,430 | 0,226 | 1,292 | 552 | 252 |
| `p510_def` | `X0Y100:X51Y149` | -0,695 | -17,553 | 90 | -0,507 | 12 | 7,517 | -0,481 | -0,695 | -0,149 | 1,029 | 541 | 246 |
| `p510_f6` | `X0Y100:X51Y149` | -0,251 | -1,864 | 15 | -0,251 | 12 | 7,568 | -0,107 | -0,009 | 0,699 | 1,516 | 545 | 253 |
| `p510_max` | `X0Y100:X51Y149` | -0,104 | -0,557 | 10 | -0,104 | 10 | 7,421 | -0,044 | -0,062 | 0,492 | 1,619 | 546 | 252 |

### Pblock rígido (18 runs, 0 células fora em todos)

| Run | Retângulo | WNS | TNS | falhas | `proximo_pc` | níveis | rota PC | RF via DMEM | RF sem DMEM | store | MMIO | slices | SLICEM |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `hp300_def` | `X8Y100:X35Y149` | -0,511 | -3,928 | 26 | -0,511 | 9 | 8,027 | -0,252 | -0,218 | 0,788 | 1,690 | 513 | 229 |
| `hp300_f6` | `X8Y100:X35Y149` | -0,371 | -3,895 | 32 | -0,371 | 9 | 7,876 | -0,295 | -0,092 | 0,354 | 1,461 | 526 | 226 |
| `hp300_max` | `X8Y100:X35Y149` | -0,585 | -19,510 | 82 | -0,585 | 12 | 7,599 | -0,363 | -0,537 | 0,629 | 1,379 | 512 | 233 |
| `hp320_def` | `X0Y105:X35Y144` | -0,113 | -0,178 | 5 | -0,013 | 12 | 6,950 | -0,113 | 0,354 | 0,399 | 2,109 | 521 | 255 |
| `hp320_f6` | `X0Y105:X35Y144` | -0,035 | -0,039 | 2 | -0,035 | 10 | 7,307 | 0,064 | 0,074 | 0,884 | 2,206 | 545 | 241 |
| `hp320_max` | `X0Y105:X35Y144` | -0,131 | -1,584 | 22 | -0,131 | 9 | 7,676 | -0,104 | -0,119 | 0,560 | 2,302 | 547 | 248 |
| `hp400_def` | `X0Y100:X35Y149` | -0,306 | -0,756 | 5 | -0,306 | 12 | 7,558 | 0,102 | 0,140 | 0,190 | 1,469 | 533 | 252 |
| `hp400_f6` | `X0Y100:X35Y149` | -0,250 | -0,686 | 7 | -0,250 | 11 | 7,354 | -0,029 | 0,028 | 0,951 | 1,964 | 529 | 264 |
| `hp400_max` | `X0Y100:X35Y149` | -0,068 | -0,289 | 6 | -0,068 | 12 | 7,093 | 0,025 | -0,058 | 0,196 | 2,095 | 532 | 252 |
| `hp400a_def` | `X2Y100:X37Y149` | -0,342 | -2,043 | 18 | -0,342 | 9 | 8,111 | -0,215 | -0,294 | 0,665 | 1,182 | 515 | 252 |
| `hp400a_f6` | `X2Y100:X37Y149` | -0,051 | -0,090 | 2 | -0,051 | 11 | 7,200 | 0,038 | 0,067 | 0,883 | 1,890 | 529 | 257 |
| `hp400a_max` | `X2Y100:X37Y149` | -0,099 | -1,120 | 19 | -0,099 | 11 | 7,796 | -0,092 | -0,064 | 0,379 | 1,407 | 556 | 244 |
| `hp400b_def` | `X4Y100:X39Y149` | +0,125 | 0,000 | 0 | 0,141 | 9 | 7,306 | 0,125 | 0,463 | 0,881 | 2,022 | 519 | 249 |
| `hp400b_f6` | `X4Y100:X39Y149` | -0,109 | -0,147 | 4 | -0,109 | 11 | 7,206 | 0,278 | 0,266 | 1,230 | 2,026 | 527 | 239 |
| `hp400b_max` | `X4Y100:X39Y149` | -0,155 | -1,146 | 15 | -0,155 | 11 | 6,989 | -0,062 | -0,154 | 0,801 | 1,954 | 521 | 246 |
| `hp510_def` | `X0Y100:X51Y149` | -0,558 | -15,986 | 76 | -0,519 | 12 | 7,677 | -0,558 | -0,427 | 0,254 | 1,540 | 521 | 234 |
| `hp510_f6` | `X0Y100:X51Y149` | -0,194 | -0,505 | 5 | -0,194 | 9 | 7,489 | -0,168 | 0,229 | 0,928 | 1,581 | 546 | 255 |
| `hp510_max` | `X0Y100:X51Y149` | -0,200 | -0,885 | 9 | -0,200 | 12 | 7,397 | 0,133 | 0,067 | 0,788 | 2,110 | 550 | 258 |

### Comparação pareada (48 runs, todas as famílias)

| Run | Retângulo | WNS | TNS | falhas | `proximo_pc` | níveis | rota PC | RF via DMEM | RF sem DMEM | store | MMIO | slices | SLICEM |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `par_sem_Default` | sem Pblock | -0,537 | -8,497 | 52 | -0,537 | 12 | 7,758 | -0,369 | -0,395 | 0,325 | 1,257 | 536 | 256 |
| `par_sem_Explore` | sem Pblock | -0,391 | -6,765 | 50 | -0,262 | 12 | 7,180 | -0,391 | -0,177 | 0,317 | 1,397 | 529 | 256 |
| `par_sem_ExtraTimingOpt` | sem Pblock | -0,274 | -1,779 | 18 | -0,232 | 11 | 7,395 | -0,274 | -0,027 | 0,296 | 1,255 | 546 | 258 |
| `par_sem_ExtraNetDelay_high` | sem Pblock | -0,106 | -0,307 | 4 | -0,106 | 9 | 7,724 | 0,038 | 0,041 | 0,464 | 1,550 | 530 | 273 |
| `par_sem_ExtraNetDelay_low` | sem Pblock | -0,509 | -17,829 | 78 | -0,400 | 11 | 7,628 | -0,326 | -0,509 | 0,813 | 1,299 | 522 | 254 |
| `par_sem_ExtraPostPlacementOpt` | sem Pblock | -0,358 | -4,354 | 34 | -0,358 | 12 | 7,311 | -0,136 | -0,335 | 0,300 | 1,273 | 537 | 257 |
| `par_sem_AltSpreadLogic_low` | sem Pblock | -0,549 | -14,142 | 59 | -0,549 | 10 | 7,864 | -0,530 | -0,168 | 0,418 | 1,554 | 519 | 266 |
| `par_sem_AltSpreadLogic_medium` | sem Pblock | -0,207 | -0,589 | 9 | -0,101 | 10 | 7,409 | -0,207 | 0,091 | 1,113 | 2,266 | 539 | 261 |
| `par_p320_Default` | `X0Y105:X35Y144` | +0,041 | 0,000 | 0 | 0,060 | 11 | 7,076 | 0,071 | 0,041 | 0,534 | 2,094 | 521 | 255 |
| `par_p320_Explore` | `X0Y105:X35Y144` | +0,034 | 0,000 | 0 | 0,034 | 12 | 7,336 | 0,181 | 0,099 | 0,654 | 2,049 | 522 | 255 |
| `par_p320_ExtraTimingOpt` | `X0Y105:X35Y144` | -0,035 | -0,039 | 2 | -0,035 | 10 | 7,307 | 0,064 | 0,074 | 0,884 | 2,206 | 545 | 241 |
| `par_p320_ExtraNetDelay_high` | `X0Y105:X35Y144` | +0,096 | 0,000 | 0 | 0,096 | 10 | 7,156 | 0,369 | 0,100 | 0,553 | 1,945 | 522 | 245 |
| `par_p320_ExtraNetDelay_low` | `X0Y105:X35Y144` | -0,377 | -4,565 | 37 | -0,229 | 12 | 7,445 | -0,377 | -0,202 | 0,373 | 1,821 | 515 | 242 |
| `par_p320_ExtraPostPlacementOpt` | `X0Y105:X35Y144` | +0,020 | 0,000 | 0 | 0,020 | 11 | 7,084 | 0,130 | 0,236 | 0,511 | 2,386 | 520 | 255 |
| `par_p320_AltSpreadLogic_low` | `X0Y105:X35Y144` | -0,272 | -2,875 | 25 | -0,272 | 12 | 7,650 | -0,152 | -0,167 | 0,421 | 1,594 | 528 | 246 |
| `par_p320_AltSpreadLogic_medium` | `X0Y105:X35Y144` | -0,116 | -0,387 | 6 | -0,084 | 11 | 7,831 | -0,116 | -0,014 | 0,332 | 1,387 | 526 | 241 |
| `par_p400_Default` | `X0Y100:X35Y149` | -0,010 | -0,010 | 1 | 0,013 | 12 | 7,249 | -0,010 | 0,595 | 0,598 | 1,430 | 533 | 252 |
| `par_p400_Explore` | `X0Y100:X35Y149` | -0,079 | -0,101 | 2 | -0,079 | 10 | 7,319 | 0,071 | 0,205 | 0,577 | 1,936 | 526 | 251 |
| `par_p400_ExtraTimingOpt` | `X0Y100:X35Y149` | -0,250 | -0,686 | 7 | -0,250 | 11 | 7,354 | -0,029 | 0,028 | 0,951 | 1,964 | 529 | 264 |
| `par_p400_ExtraNetDelay_high` | `X0Y100:X35Y149` | -0,439 | -1,601 | 15 | -0,439 | 10 | 7,720 | -0,095 | 0,143 | 0,303 | 1,391 | 521 | 243 |
| `par_p400_ExtraNetDelay_low` | `X0Y100:X35Y149` | -0,438 | -9,675 | 58 | -0,438 | 12 | 7,733 | -0,385 | -0,185 | 0,546 | 1,298 | 536 | 250 |
| `par_p400_ExtraPostPlacementOpt` | `X0Y100:X35Y149` | -0,103 | -0,235 | 5 | -0,067 | 12 | 7,613 | -0,103 | 0,084 | 0,384 | 1,529 | 537 | 252 |
| `par_p400_AltSpreadLogic_low` | `X0Y100:X35Y149` | -0,222 | -2,319 | 20 | -0,175 | 12 | 7,135 | -0,222 | 0,089 | 0,683 | 2,198 | 530 | 245 |
| `par_p400_AltSpreadLogic_medium` | `X0Y100:X35Y149` | -0,453 | -6,188 | 47 | -0,453 | 11 | 7,633 | -0,276 | -0,212 | -0,160 | 1,812 | 519 | 245 |
| `par_q1_Default` | `X0Y102:X35Y141` | -0,180 | -1,731 | 19 | -0,153 | 10 | 7,814 | -0,180 | -0,176 | 0,435 | 0,987 | 530 | 250 |
| `par_q1_Explore` | `X0Y102:X35Y141` | -0,206 | -0,525 | 9 | -0,206 | 11 | 7,345 | -0,071 | 0,231 | 1,026 | 1,342 | 534 | 250 |
| `par_q1_ExtraTimingOpt` | `X0Y102:X35Y141` | -0,473 | -9,189 | 46 | -0,235 | 9 | 7,638 | -0,473 | 0,045 | 0,613 | 1,996 | 531 | 229 |
| `par_q1_ExtraNetDelay_high` | `X0Y102:X35Y141` | -0,087 | -0,087 | 1 | 0,086 | 12 | 6,913 | 0,158 | -0,087 | 0,207 | 1,516 | 519 | 245 |
| `par_q1_ExtraNetDelay_low` | `X0Y102:X35Y141` | -0,075 | -0,102 | 3 | -0,075 | 9 | 7,770 | 0,066 | -0,003 | 0,753 | 1,445 | 521 | 247 |
| `par_q1_ExtraPostPlacementOpt` | `X0Y102:X35Y141` | -0,289 | -1,300 | 11 | -0,289 | 12 | 7,551 | -0,030 | 0,065 | 0,995 | 1,562 | 530 | 248 |
| `par_q1_AltSpreadLogic_low` | `X0Y102:X35Y141` | -0,044 | -0,075 | 2 | -0,044 | 12 | 7,356 | 0,204 | 0,171 | 0,562 | 2,110 | 520 | 253 |
| `par_q1_AltSpreadLogic_medium` | `X0Y102:X35Y141` | -0,330 | -4,187 | 37 | -0,202 | 12 | 7,217 | -0,330 | -0,318 | 0,434 | 1,359 | 525 | 247 |
| `par_q2_Default` | `X0Y109:X35Y148` | -0,166 | -0,815 | 13 | -0,166 | 10 | 7,452 | -0,133 | 0,052 | 0,908 | 1,372 | 526 | 249 |
| `par_q2_Explore` | `X0Y109:X35Y148` | -0,143 | -0,297 | 5 | -0,033 | 11 | 7,492 | 0,166 | -0,143 | 1,215 | 1,622 | 523 | 248 |
| `par_q2_ExtraTimingOpt` | `X0Y109:X35Y148` | -0,437 | -6,487 | 44 | -0,357 | 11 | 7,806 | -0,437 | 0,169 | 0,584 | 1,757 | 545 | 235 |
| `par_q2_ExtraNetDelay_high` | `X0Y109:X35Y148` | -0,190 | -0,420 | 6 | -0,190 | 9 | 7,463 | -0,079 | 0,127 | 0,684 | 1,205 | 542 | 251 |
| `par_q2_ExtraNetDelay_low` | `X0Y109:X35Y148` | -0,289 | -2,056 | 21 | -0,194 | 9 | 7,842 | -0,094 | -0,289 | 0,228 | 1,531 | 528 | 249 |
| `par_q2_ExtraPostPlacementOpt` | `X0Y109:X35Y148` | -0,080 | -0,082 | 2 | 0,016 | 12 | 7,382 | -0,002 | -0,080 | 0,891 | 1,235 | 531 | 249 |
| `par_q2_AltSpreadLogic_low` | `X0Y109:X35Y148` | -0,336 | -2,741 | 22 | -0,336 | 9 | 8,114 | -0,089 | -0,330 | 0,513 | 1,429 | 547 | 249 |
| `par_q2_AltSpreadLogic_medium` | `X0Y109:X35Y148` | -0,341 | -1,055 | 7 | -0,341 | 12 | 7,518 | -0,207 | -0,056 | 0,469 | 1,706 | 522 | 248 |
| `par_q3_Default` | `X2Y105:X37Y144` | -0,559 | -11,918 | 57 | -0,559 | 12 | 7,609 | -0,473 | -0,069 | 0,632 | 2,107 | 518 | 237 |
| `par_q3_Explore` | `X2Y105:X37Y144` | -0,240 | -3,110 | 32 | -0,239 | 10 | 7,500 | -0,240 | 0,033 | 0,598 | 2,158 | 515 | 238 |
| `par_q3_ExtraTimingOpt` | `X2Y105:X37Y144` | -0,242 | -2,028 | 15 | 0,020 | 11 | 7,234 | -0,242 | 0,131 | 0,417 | 1,022 | 525 | 246 |
| `par_q3_ExtraNetDelay_high` | `X2Y105:X37Y144` | -0,199 | -0,924 | 9 | 0,019 | 12 | 7,228 | -0,199 | 0,222 | 0,134 | 2,099 | 529 | 251 |
| `par_q3_ExtraNetDelay_low` | `X2Y105:X37Y144` | -0,303 | -1,374 | 12 | -0,209 | 12 | 7,170 | -0,303 | -0,095 | 0,262 | 2,072 | 527 | 243 |
| `par_q3_ExtraPostPlacementOpt` | `X2Y105:X37Y144` | -0,216 | -1,465 | 18 | -0,216 | 12 | 7,516 | -0,149 | -0,002 | 0,842 | 1,851 | 527 | 238 |
| `par_q3_AltSpreadLogic_low` | `X2Y105:X37Y144` | -0,130 | -0,268 | 5 | -0,004 | 12 | 7,286 | -0,130 | 0,155 | 0,720 | 1,780 | 518 | 247 |
| `par_q3_AltSpreadLogic_medium` | `X2Y105:X37Y144` | -0,166 | -0,243 | 3 | 0,244 | 9 | 7,277 | -0,166 | -0,040 | 1,258 | 1,486 | 525 | 242 |

### Pré-roteamento (9 runs)

Base de cada um: o `routed.dcp` do run `base_*` do mesmo fluxo. No `max`, um `phys_opt_design -directive Explore` depois da nova rota.

| Run | redes pré-roteadas | WNS | TNS | falhas | `proximo_pc` | níveis | rota PC | RF via DMEM | RF sem DMEM | store | MMIO | slices | SLICEM |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `pre20_def` | 109 | -0,774 | -27,066 | 80 | -0,582 | 12 | 7,627 | -0,774 | -0,443 | 0,084 | 1,339 | 527 | 255 |
| `pre20_f6` | 84 | -0,347 | -4,015 | 38 | -0,328 | 12 | 7,525 | 0,012 | -0,347 | 0,318 | 1,355 | 546 | 258 |
| `pre20_max` | 77 | -0,266 | -5,720 | 44 | -0,266 | 12 | 7,444 | 0,049 | -0,213 | 0,586 | 1,320 | 527 | 260 |
| `pre50_def` | 176 | -0,536 | -13,090 | 60 | -0,495 | 12 | 7,512 | -0,536 | -0,475 | 0,288 | 1,272 | 527 | 255 |
| `pre50_f6` | 171 | -0,263 | -3,729 | 29 | -0,259 | 11 | 7,345 | -0,234 | -0,263 | 0,256 | 1,074 | 546 | 258 |
| `pre50_max` | 195 | -0,660 | -35,056 | 97 | -0,660 | 11 | 7,924 | -0,609 | -0,617 | 0,477 | 1,060 | 527 | 260 |
| `pre200_def` | 386 | -0,511 | -10,942 | 60 | -0,511 | 12 | 7,528 | -0,339 | -0,505 | 0,369 | 1,292 | 527 | 255 |
| `pre200_f6` | 342 | -0,447 | -7,737 | 59 | -0,439 | 11 | 7,600 | -0,447 | -0,144 | -0,005 | 1,060 | 546 | 258 |
| `pre200_max` | 391 | -0,530 | -29,501 | 93 | -0,528 | 11 | 7,735 | -0,530 | -0,525 | 0,576 | 1,115 | 527 | 260 |

### Combinações que fecham 100 MHz (8 runs)

Cada uma é reproduzível com o mesmo RTL, o mesmo `.mem` e o mesmo `synth.dcp`. Escolhidas entre muitas tentativas: não provam que o Pblock é melhor em geral e precisam ser procuradas de novo se o RTL ou o programa mudar.

| WNS | Run | Pblock | Fluxo |
| --: | :-- | :-- | :-- |
| +0,125 | `hp400b_def` | rígido `X4Y100:X39Y149` | padrão |
| +0,096 | `par_p320_ExtraNetDelay_high` | rígido `X0Y105:X35Y144` | `ExtraNetDelay_high` + `phys_opt` |
| +0,041 | `par_p320_Default` | rígido `X0Y105:X35Y144` | `Default` + `phys_opt` |
| +0,034 | `par_p320_Explore` | rígido `X0Y105:X35Y144` | `Explore` + `phys_opt` |
| +0,030 | `p400_max` | flexível `X0Y100:X35Y149` | esforço máximo |
| +0,020 | `par_p320_ExtraPostPlacementOpt` | rígido `X0Y105:X35Y144` | `ExtraPostPlacementOpt` + `phys_opt` |
| +0,006 | `p320_def` | flexível `X0Y105:X35Y144` | padrão |
| +0,000 | `p400a_max` | flexível `X2Y100:X37Y149` | esforço máximo |

### Runs da GUI (lidos dos relatórios, sem Pblock; síntese `synth_1` de 11/12)

| Run | WNS | TNS | falhas | Diretivas (`opt` / `place` / `phys_opt` / `route`) |
| :-- | --: | --: | --: | :-- |
| `maior_esforco` | -0,149 | -1,871 | 26 | `Explore` / `Explore` / `Explore` / `Explore -tns_cleanup` + `phys_opt Explore` depois da rota |
| `impl_8` | -0,227 | -2,134 | 22 | - / `SSI_HighUtilSLRs` / `Explore` / `Explore` |
| `impl_7` | -0,239 | -1,960 | 22 | `Explore` / `ExtraNetDelay_low` / `AggressiveExplore` / `NoTimingRelaxation` |
| `impl_6` | -0,274 | -1,779 | 18 | - / `ExtraTimingOpt` / `Explore` / `NoTimingRelaxation` |
| `impl_4`, `5`, `10`, `11`, `12` | -0,304 | -4,960 | 44 | `Explore` / `Auto_1`..`3` / `AggressiveExplore` / `NoTimingRelaxation` |
| `impl_16` | -0,330 | -7,676 | 54 | `Explore` / `WLDrivenBlockPlacement` / `Explore` / `Explore` |
| `impl_13` | -0,359 | -6,212 | 49 | `Explore` / `Explore` / `Explore` / `Explore` |
| `impl_15` | -0,522 | -26,741 | 111 | `ExploreWithRemap` / `Explore` / `Explore` / `NoTimingRelaxation` + `phys_opt` |
| `impl_9` | -0,654 | -20,323 | 68 | (diretivas não lidas) |

O `maior_esforco` é melhor que o `synth.ps1 -MaxEffort` (-0,296 ns). Os dois diferem em `opt_design` (`Explore` × `ExploreWithRemap`), no `-tns_cleanup` da rota e na síntese (projeto da GUI × non-project); qual deles causa a diferença não foi testado.

### Busca automática de Pblock (`scripts/busca_pblock.py`)

```powershell
python scripts\busca_pblock.py
```

- **Espaço:** quatro laços (`X0` 0 a 12 de 2 em 2, `Y0` 90 a 115 de 5 em 5, largura 32/36/40/44, altura 40/45/50), filtrados por 306 a 520 SLICEM: 427 posições (com o run sem Pblock), em `maior_esforco`, `impl_1` e `impl_1_sem_phys` = 1281 runs. A ordem começa no melhor conhecido e se afasta dele. Sem algoritmo genético: a lista fixa permite retomar e saber quando acabou.
- **Entrada:** cópia da `synth_1` da GUI e do XDC sem as linhas de Pblock, feita na primeira execução (`build/busca_pblock/<nome>/base`). RTL ou programa novo: sintetizar na GUI e usar `--nome`.
- **Planilha:** `build/busca_pblock/<nome>/resultados.csv`, gravada antes e depois de cada run; o que foi interrompido roda de novo.
- **Tempo:** 3 runs em paralelo fizeram ~45 runs/h (com a máquina também sintetizando); a busca inteira leva mais de uma noite.
- **Conferido em 12/12:** com o retângulo aplicado deu +0,125 / +0,023 / -0,008 ns (`impl_1_sem_phys` / `maior_esforco` / `impl_1`), iguais à reprodução anterior; sem Pblock, `maior_esforco` -0,149 ns, igual ao run da GUI. Queda no meio de um run, Ctrl+C, retomada, planilha bloqueada e fim da busca testados.

## Rodada de 10/12/2026 (protótipos dos artigos refeitos com a IMEM gravável)

Pergunta: com a IMEM em LUTRAM gravável (troca de programa sem síntese), os protótipos de 25/11 ainda rendem? Base `lit_base` = `main` `8d304c2`. Fluxo da implementação 6 da GUI (`Performance_ExtraTimingOpt`): `opt_design`, `place_design -directive ExtraTimingOpt`, `phys_opt_design -directive Explore`, `route_design -directive NoTimingRelaxation`, sem `phys_opt` pós-route. Medido com uma cópia do `synth.ps1` com o parâmetro `-PhysOptDirective` (só nos protótipos, em `build/prototipos/lit_*`, fora do git). O RTL dos protótipos foi reescrito a partir da descrição de 25/11 (só o pB2 estava salvo). pA, pB e pC passam 12/12 testbenches; o pB2 passa nos testes de sistema e falha em `tb_alu`/`tb_execution`, que não conhecem a porta nova (como em 30/11).

| Tag | WNS (ns) | TNS / endpoints | LUTs | próximo PC | RF via RAM (load) | RF sem RAM (ALU) | store |
| :-- | --: | --: | --: | --: | --: | --: | --: |
| lit_base | **+0,047** | 0 / 0 | 1875 | +0,287 | +0,047 | +0,213 | +0,331 |
| lit_pA | −0,225 | −1,899 / 22 | 1874 | −0,092 | −0,225 | −0,165 | +0,556 |
| lit_pB | −0,597 | −14,248 / 66 | 1795 | −0,492 | −0,377 | −0,597 | +0,344 |
| lit_pB2 | −0,471 | −8,832 / 49 | 1777 | −0,243 | +0,139 | −0,471 | +0,200 |
| lit_pC | −0,454 | −4,276 / 26 | 1875 | −0,454 | −0,234 | −0,250 | +0,601 |

- **Nenhum ganha.** pA e pC pioram como em 25/11. O pB2, que era o único que ganhava, agora perde 0,52 ns (no limite do ruído de ~0,5 ns), e só economiza 98 LUTs (eram 119).
- **Por que o pB2 deixou de render:** em 25/11 a família da ALU passava pelo deslocador e ele a encurtava. Agora as famílias estão empatadas em volta da IMEM gravável (próximo PC → RAMD64E com fanout ~880). O pior caminho do pB2 é instrução → decodificação do operando B → somador da ALU (8 CARRY4) → RF, com 16 níveis: o deslocador saiu do caminho, mas o placement mudou e o somador piorou.
- Medido só no fluxo da impl_6; o padrão e o `-MaxEffort` não foram refeitos.

### Decodificação rasa e somador de escrita da IMEM

Mesma base e mesmo fluxo. A decodificação rasa dos seletores já tinha sido testada em 21/11 (`ad`, `ac2s`); aqui foi refeita (o código do `ad` não foi guardado, então `lit_ad` é uma reimplementação) e ganhou a variante `is_sub` pelos fios, que não tinha sido medida. Os testes de sistema passam em todos. `tb_control_unit`/`tb_decoder` falham em `lit_dsel`/`lit_ad` porque os seletores passam a ter outro valor onde o datapath não os usa; `tb_alu`/`tb_execution` falham em `lit_dsub`/`lit_pB2sub` pelas portas novas.

Folga por família em ns (níveis de lógica entre parênteses):

| Tag | Mudança | WNS | LUTs | próximo PC | load | ALU → RF | store |
| :-- | :-- | --: | --: | --: | --: | --: | --: |
| lit_base | — | +0,047 | 1875 | +0,287 (11) | +0,047 (12) | +0,213 (9) | +0,331 (8) |
| lit_dsel | seletores A/B direto dos bits da instrução | −0,112 | 1900 | −0,069 (10) | +0,536 (10) | −0,112 (10) | +1,033 (7) |
| lit_dsub | `is_sub` e seleção de SLT por 1 LUT a partir da instrução (portas novas na `alu`) | −0,129 | 1935 | −0,041 (12) | +0,125 (11) | −0,129 (17) | +1,206 (6) |
| lit_pB2sub | pB2 + `is_sub` pelos fios | −0,743 | 1842 | −0,627 (12) | −0,743 (11) | −0,577 (10) | +0,797 (9) |
| lit_ad | seletores A/B + `alu_control` + imediato rasos | +0,046 | 1851 | +0,175 (11) | +0,046 (12) | +0,190 (10) | +0,974 (9) |
| lit_waddr | somador próprio de 12 bits (`keep`) para o endereço de escrita da IMEM | −0,607 | 1920 | −0,456 (12) | −0,607 (11) | −0,310 (16) | +0,178 (9) |

- **Decodificação rasa:** continua sem ganho, como em 21/11. `lit_ad` empata com a base (−24 LUTs, dentro do ruído). `lit_dsel` encurta o load em 2 níveis, mas a ALU passa a ser o pior caminho.
- **`is_sub` pelos fios:** não melhora nem sobre a base nem sobre o pB2.
- **`lit_waddr`:** o fanout da rede de endereço da DMEM caiu de 1026 para 146, como esperado, mas o atraso dessa rede não caiu (1,20 → 1,35 ns) e o WNS piorou 0,65 ns. Neste placement, cortar o fanout não encurtou a rede.
- Só o fluxo da impl_6 foi medido. Diferenças abaixo de ~0,5 ns são ruído de placement.

### Barramento de resultados (operandos)

Plano `docs/planos/2026-12-10-barramento-resultados.md`. `AUIPC` passa a usar o `PC + imm` do somador do alvo de desvio, `JAL`/`JALR` gravam `PC+4` direto no write-back (mux de 4 fontes), o mux A da ALU some e o B vira 2:1. Critério: entrar só se o WNS na impl_6 passasse o da base. Testes de sistema 4/4.

| Tag | WNS (ns) | LUTs | F7 | próximo PC | load | ALU → RF | store |
| :-- | --: | --: | --: | --: | --: | --: | --: |
| lit_base | +0,047 | 1875 | 130 | +0,287 (11) | +0,047 (12) | +0,213 (9) | +0,331 (8) |
| lit_rb | −0,775 | 1993 | 162 | −0,775 (12) | −0,547 (12) | −0,245 (10) | +0,456 (8) |

- **Não entra.** Em vez de economizar LUTs, gastou 118 a mais.
- **Próximo PC** foi a família que mais piorou (−1,06 ns). Era o risco apontado no plano: o `write_back` passa a carregar a saída do somador do alvo, que alimenta o mux do próximo PC e a IMEM.
- Medido só na impl_6, uma vez.

### Duas cópias do banco de registradores

Cópia A para a ALU e o dado do store; cópia B para o comparador dos desvios, o somador do endereço (com as flags de região) e a base do `JALR`. Escrita igual nas duas, com `DONT_TOUCH` para a síntese não fundi-las. Testbenches 12/12 (o `tb_execution` do protótipo liga as portas novas aos mesmos sinais).

| Tag | WNS (ns) | LUTs | LUTRAM | próximo PC | load | ALU → RF | store |
| :-- | --: | --: | --: | --: | --: | --: | --: |
| lit_base | +0,047 | 1875 | 876 | +0,287 (11) | +0,047 (12) | +0,213 (9) | +0,331 (8) |
| lit_rf2 | +0,008 | 1942 | 920 | +0,011 (9) | +0,273 (12) | +0,008 (17) | +1,832 (7) |

- **Empata com a base** (−0,04 ns, ruído) e gasta 67 LUTs a mais (44 de LUTRAM). Não entra.
- O store ganhou 1,5 ns e o load 0,23 ns, mas o próximo PC e a ALU perderam o mesmo tanto e continuam no limite.
- Medido só na impl_6, uma vez.

## Nota para o TCC: o caminho crítico muda com a estratégia de implementação

Com o mesmo RTL, só trocar a estratégia de implementação (o posicionamento) muda qual é o caminho crítico. Exemplo de 10/12/2026: na `impl_6` (`Performance_ExtraTimingOpt`, WNS +0,047 ns) o pior caminho é o de um load (`LB`); na `impl_3` (`Performance_Auto_1`, WNS −0,137 ns) é o de um desvio condicional.

**Pendente:** refazer esse teste com o RTL final, para ver como ficou. Os números acima só valem para o RTL atual.

## Rodada de 25/11/2026 (ideias dos artigos, [REFERENCIAS_ARTIGOS.md](REFERENCIAS_ARTIGOS.md))

Objetivo: folga além dos 100 MHz para funcionalidades futuras. Base `cmp_funct3_jalr` (+0,091 / +0,141, 1159 / 1176 LUTs). Protótipos fora do repositório, programa da placa, todos com `run_tb.ps1` passando (pB2: `tb_core` e `tb_program`, porque muda portas da `alu`/`execution`). O pB2 está salvo na tag `exp/pB2` (só registro, não integrar como está), com os relatórios em `build/prototipos/pB2` (fora do git). Na tag, em 30/11, passam 8 de 10 testbenches: falham `tb_alu` e `tb_execution`, que não foram adaptados às portas novas.

| Tag | Mudança (artigo) | WNS padrão / máximo | LUTs | Conclusão |
| :-- | :-- | --: | --: | :-- |
| pA | saída da `alu` como OR de resultados mascarados por seletores one-hot (RVCoreP, Metzgen) | −0,101 / +0,049 | 1121 / 1138 | pior: a família da ALU ganha níveis (17 no padrão); o `case` já mapeava bem |
| pB | um só deslocador à direita; no SLL a palavra entra e sai invertida, no SRA o preenchimento é `a[31]` (Pillmeier, Neto, Metzgen) | −0,047 / +0,212 | 1039 / 1061 | −120 LUTs; no máximo a família da ALU vai de +0,206 a +0,397. No padrão o pior vira instrução → seletor do B (fanout 65) → `b[4:0]` (fanout 85) → deslocador → RF |
| pC | faixa/sinal aplicados à RAM e ao MMIO em separado, região e validade só no fim, com `keep` nas redes intermediárias (RVCoreP, XAPP522) | −0,092 / +0,131 | 1171 / 1182 | pior. Terceira tentativa no final do load (depois de `load_regiao_fim` e `ac2w`): abandonar essa alavanca |
| **pB2** | pB + `shamt` direto da instrução: `instr[5] ? rs2[4:0] : instr[24:20]` (portas novas `alu.shamt_i`, `execution.op_reg_i`/`shamt_imm_i`) | **+0,353 / +0,158** | **1040 / 1053** | **ganha nos dois fluxos** e −119 LUTs. No padrão as famílias ficam empatadas em +0,35 (PC, load, ALU) |

**Por que o pB2 funciona:** o deslocador deixa de esperar a decodificação do mux B (2–3 LUTs e fanout alto) e passa a ser configurado por fios da instrução, como o comparador de 21/11. Com um deslocador só, sobra área e o placement fica mais compacto.

## Protótipo DL3Rg (24–25/11/2026, clock de 9 ns)

Busca por folga bem além dos 100 MHz, em cópias fora do repositório (o RTL do projeto não mudou). A versão completa está na tag `exp/dl3rg` (só registro, não integrar como está; **o XDC da tag está em 9 ns**), com os relatórios em `build/prototipos/DL3Rg` (fora do git). As decisões, o que falta verificar e o que muda se for incorporado estão no `notas.md`, seção 6. O plano foi adiado em 25/11.

As três mudanças (todas continuam monociclo):

1. **Pré-decodificação na ROM:** o imediato e os sinais de controle de cada palavra são calculados na elaboração, como colunas extras da ROM, e registrados junto com a instrução. Tira 2–3 LUTs de decodificação do começo dos caminhos da ALU, do deslocamento e do load.
2. **Duas leituras da ROM em paralelo** (PC+4 e destino do desvio): o comparador só escolhe qual palavra é registrada, e o mux do próximo PC sai da frente da ROM.
3. **Load/write-back reestruturado:** a `data_memory` entrega a palavra crua da RAM; faixa de byte, sinal e escolha RAM/MMIO/ALU ficam em 1–2 LUTs depois dela (`keep` no `write_back`).

Medições com o programa da placa e o clock apertado para 9 ns (Fmax = 1000 / (9 − WNS)):

| Protótipo | Mudanças | Padrão | Esforço máximo | LUTs | FFs |
| :-- | :-- | --: | --: | --: | --: |
| `base9` | nenhuma (RTL de 21/11) | 99,4 MHz (−1,059) | 104,0 MHz (−0,620) | 1193 | 98 |
| `L` | só a 3 | 100,7 MHz (−0,929) | 110,4 MHz (−0,056) | 1192 | 98 |
| `RL3` | 2 + 3 | 102,9 MHz (−0,717) | 109,1 MHz (−0,163) | 1434 | 98 |
| `DR` | 1 + 2 (tabelas na versão anterior) | não medido | 112,5 MHz (+0,115) | 1827 | 123 |
| **`DL3Rg`** | **1 + 2 + 3** | **112,8 MHz (+0,136)** | **113,1 MHz (+0,157)** | **1596** | **122** |

- Custa **+34–35% de LUTs** contra o RTL atual nas mesmas condições (1193 → 1596 no padrão; 1231 → 1668 no máximo), sem BRAM nem DSP. No `DL3Rg` padrão, os piores caminhos terminam no banco de registradores, saindo do PC ou da instrução registrada.
- Isoladas, as mudanças rendem pouco: próximo PC, load e ALU estão empatados, e encurtar um só passa o limite para o próximo. A pré-decodificação é o que destrava o fluxo padrão (`RL3` → `DL3Rg`).
- PLL a 110 MHz (`DL3Rpll`, esforço máximo): WNS −0,04 ns, no limite.
- Não medido: o ganho a 10 ns (a folga de ~+1 ns é extrapolada), o `DRg` (1 + 2 sem a 3) no fluxo padrão e a combinação com o pB2, que ataca a mesma família da ALU.
- Na tag, em 30/11, passam 5 de 10 testbenches (o `tb_program` passa). Falham `tb_core` (as tabelas saem de uma cópia do `$readmemh` e não acompanham o programa gravado pelo teste), `tb_decoder` e `tb_instruction_fetch`; `tb_data_memory` e `tb_write_back` não elaboram (portas alteradas).
- A IMEM precisa continuar só de leitura (as tabelas são calculadas na síntese), o que compete com trocar o programa sem reimplementar (`notas.md`, Objetivo 1).

**Armadilhas do Vivado:** decodificar a saída da ROM e registrar o resultado não é absorvido pela ROM (90,6 MHz), por isso a tabela é calculada na elaboração; uma tabela de `struct` virou BRAM mesmo com `rom_style = "distributed"` (achatar para `logic [$bits(ctrl_t)-1:0]`); indexar a tabela dentro do `always_ff` vira BRAM e derrubou o xsim (ler por `assign` e registrar o resultado); um `assign tab[w] = f(mem[w])` por palavra (generate) reduz a ROM a constantes e economizou 197 LUTs (`DL3R` 1793 → `DL3Rg` 1596) com o mesmo timing.

## Rodada de 21/11/2026 (plano `docs/planos/2026-11-21-margem-100mhz.md`)

Ponto de partida: `ir_search` (−0,228 / +0,008), com as famílias empatadas a ~0,1 ns. Método novo: `scripts/familias.tcl`, chamado pelo `synth.ps1`, mede a pior folga de cada família (`familias.txt` e a tabela no `resumo.txt`). Os candidatos foram ranqueados em protótipos fora do repositório; só os que ganharam nos dois fluxos entraram no projeto.

### Protótipos (WNS padrão / máximo, em ns; mudanças cumulativas)

| Tag | Mudança | WNS | LUTs | Conclusão |
| :-- | :-- | --: | --: | :-- |
| A | x0 no array do banco, sem o mux de zero na leitura | −0,213 / +0,053 | 1162 | entra: −104 LUTs, uma LUT a menos em todo caminho que lê o banco, fanout dos campos `rs1`/`rs2` de 69 para 34 |
| ac | A + comparador em cadeia única com o modo vindo do `alu_control` | −0,547 / — | 1172 | pior: a decodificação do `alu_control` (3 LUTs + MUXF7) ficou em série com a cadeia |
| ad | A + decodificação rasa (seletores A/B, imediato, `alu_control`) | −0,371 / — | 1223 | pior; +61 LUTs |
| acd | ac + ad | −0,481 / +0,018 | 1203 | pior |
| **ac2** | A + comparador em cadeia única com o modo pelo `funct3` + base do alvo sem `enable` (+ JALR com `OP_BIR` sem `funct3`) | **+0,091 / +0,141** | 1159 | **entra**: o próximo PC sai do topo |
| ac2r | ac2 + reset nos pinos S/R dos FFs, fora do mux do próximo PC | +0,016 / +0,163 | 1166 | ruído (o próximo PC já tem folga) |
| ac2m | ac2 + imediato dedicado ao endereço de load/store | −0,162 / +0,110 | 1128 | o imediato sai do caminho do load, mas o WNS não melhora; só o store ganha (+0,8 ns) |
| ac2w | ac2 + leitura da `data_memory` reorganizada (faixa/sinal direto na palavra da RAM, RAM × MMIO por último) | +0,008 / +0,092 | 1158 | sem ganho: o Vivado funde o mux final da ALU na LUT do write-back e a escolha RAM × MMIO continua numa LUT separada (4 LUTs depois da RAM) |
| ac2s | ac2 + `shamt` dedicado + seletores A/B rasos | −0,127 / +0,047 | 1187 | melhora o deslocamento no máximo, mas o load piora |

O comparador novo foi conferido contra um modelo de referência em 3,6 milhões de casos, e o `tb_execution` ganhou os testes 59 (4000 vetores aleatórios) e 60 (pares de bordas × 6 desvios).

### Folga por família (padrão / máximo)

| Família | base (`ir_search`) | x0_fisico | cmp_funct3_jalr |
| :-- | --: | --: | --: |
| próximo PC | −0,228 / +0,008 | −0,150 / +0,053 | +0,201 / +0,278 |
| escrita no RF via RAM de dados (load) | +0,175 / +0,026 | +0,192 / +0,327 | +0,184 / +0,141 |
| escrita no RF sem a RAM (ALU, deslocamento, flag de região) | +0,257 / +0,039 | −0,213 / +0,092 | +0,091 / +0,206 |
| store | +0,656 / +0,448 | +0,555 / +0,840 | +0,258 / +0,708 |
| saídas MMIO | +1,980 / +1,666 | +2,505 / +2,297 | +1,298 / +1,772 |

- **Esforço máximo:** todas as famílias melhoram.
- **Fluxo padrão:** store e MMIO perdem folga, mas continuam longe do pior.

### Por que funcionou

- **x0 físico:** o mux `rs == 0 ? 0 : RAM` era uma LUT6 por bit (dado + 5 bits do endereço) logo depois da LUTRAM, no começo do load, da ALU, do JALR e da flag de região. Também pendurava 32 cargas em cada bit dos campos `rs1`/`rs2` da instrução. Sozinho não move o WNS do padrão (lá a família "RF sem RAM", 82% rota, piorou 0,47 ns), mas libera as famílias para o comparador render.
- **Comparador:** antes eram 3 comparações em paralelo, escolhidas depois pelo `alu_control`, e depois a decisão: 3 LUTs entre a cadeia e a ROM. Agora:
  - uma cadeia só, configurada pelo `funct3`, que é fio da instrução: dígitos de 2 bits, carry de `lt + (lt ^ eq) + cin`; com sinal = bit 31 invertido;
  - a decisão pré-calculada (o que fazer com a comparação verdadeira e com a falsa).

  Sobra 1 LUT até o mux do próximo PC.
- **Lição:** configurar a cadeia pelo `alu_control` (protótipo ac) piorou, porque um seletor decodificado na frente de uma cadeia de carry entra em série com ela.
- **Linha do JALR:** sem ela (`cmp_funct3`), o mesmo RTL estrutural deu −0,256 / +0,050. A diferença é de placement: a linha muda o netlist em ~2 LUTs. O resultado com a linha é determinístico no script; o run da GUI pode variar.

### O que limita agora (+0,09 / +0,14 ns)

- **Flag de região → load → RF** (padrão): rs1 → carry de 12 bits → flag MMIO/página → escolha RAM × MMIO → faixa/sinal → write-back, 77% rota.
- **Load** (máximo): rs1 → somador → RAM de dados (fanout 138) → 4 LUTs → RF.
- **Próximas alavancas** (não medidas nesta rodada):
  - seletor de write-back de 2 bits codificado no controle, para a escolha RAM × MMIO e o mux da ALU caberem na última LUT;
  - AUIPC pelo somador do alvo e `PC+4` direto no write-back. Isso tira o mux A da ALU e a 3ª entrada do B;
  - duplicar o somador do endereço para dividir o fanout de 138.

## Experimentos de hierarquia (24–25/11/2026)

Pergunta: a divisão em módulos muda o resultado? Todas as variantes partem de `cmp_funct3_jalr` e copiam o RTL sem mudar a lógica; todas passam nos 10 testbenches. Cada uma está guardada num commit com a tag `exp/<nome>` (no GitHub; não integrar, só registro): `git checkout exp/hier_div_v1` recupera o código. As branches e os worktrees foram apagados.

### Menos hierarquia: tudo dentro do `core` (programa placa)

| Tag | Variante | WNS (ns) | TNS (ns) / endpoints | LUTs | F7/F8 |
| :-- | :-- | --: | --: | --: | --: |
| — | hierárquico (`hier_paralelo`) | **+0,091** | 0 / 0 | 1159 | 143/32 |
| `exp/core_unico` | submódulos copiados para o `core.sv` em blocos `if (1) begin : nome` | −0,143 | −0,751 / 11 | 1211 | 188/32 |
| `exp/core_plano` | o mesmo num só escopo, sem os blocos (sinais renomeados) | −0,224 | −1,055 / 19 | 1198 | 188/32 |
| `exp/core_plano_a1`..`a4` | `core_plano` com as seções em 4 ordens diferentes no arquivo | −0,224 | −1,055 / 19 | 1198 | 188/32 |

- **A ordem do código não importa:** as 4 reordenações deram `util.rpt` idêntico e `timing.rpt` igual, exceto nomes de redes gerados pelo Vivado.
- **A forma do código importa:** com blocos nomeados ou sem eles, o resultado muda (−0,143 × −0,224 ns).
- **Achatar piora:** sem as fronteiras de módulo, a síntese junta lógica de blocos vizinhos (+45 F7, +40–50 LUTs) e o timing piora ~0,3 ns.

### Mais hierarquia: submódulos novos

WNS em ns (endpoints violando); LUTs entre parênteses. Referência refeita com o programa `selftest` (`hier_selftest`), porque as variantes usaram o padrão do script.

| Tag | Divisão | selftest | selftest `-MaxEffort` | placa |
| :-- | :-- | --: | --: | --: |
| — | hierárquico (referência) | −0,070 (5) (1156) | +0,211 (1154) | +0,091 (1159) |
| `exp/hier_div_v1` | `execution` → `branch_comparator`, `branch_unit`, `mem_addr_unit` | +0,016 (1150) | +0,234 (1153) | −0,350 (19) (1168) |
| `exp/hier_div_v2` | `data_memory` → `mmio`, `load_align`, `store_align` | −0,097 (2) (1164) | | |
| `exp/hier_div_v3` | `alu` → `alu_arith`, `alu_logic`, `alu_shift` | **−0,293 (29) (1227)** | | |
| `exp/hier_div_v4` | `control_unit` → `main_decoder`, `alu_decoder` (equivalência conferida em 2^17 combinações) | −0,136 (14) (1156) | | |
| `exp/hier_div_v5` | `search` → `next_pc` (PC+4 e mux do próximo PC) | +0,049 (1161) | +0,219 (1164) | +0,028 (1167) |
| `exp/hier_div_v6` | V4 + V5 | −0,030 (1) (1153) | | |
| `exp/hier_div_v7` | V1 + V5 | −0,140 (4) (1155) | +0,095 (1168) | −0,082 (1) (1170) |

- **Só a ALU dividida muda a lógica:** são +71 LUTs e −0,29 ns, porque somador, lógica e shift deixam de compartilhar LUTs e o mux final fica de fora. A ALU fica num módulo só.
- **As outras divisões ficam no ruído:**
  - a área quase não muda (±15 LUTs) e o F7/F8 fica igual;
  - a ordem entre as variantes troca de programa para programa (V1 é a melhor no selftest e a pior na placa);
  - com `-MaxEffort`, hierárquico, V1 e V5 empatam (+0,21 a +0,23 ns);
  - V7 (V1 + V5) foi pior que cada uma separada.
- **Conclusão:** a hierarquia atual já está boa. Achatar piora, e dividir mais não ajuda no timing. Divisões como a V1 só valeriam pela organização do código.
- **Referência com o selftest:** o estado atual dá −0,070 ns com o selftest e +0,091 ns com o programa da placa. Compare sempre com o mesmo programa.

## Diagnóstico após `ir_search` (04/11/2026)

O RTL fecha 100 MHz só com o fluxo de esforço máximo, e com margem mínima (+0,008 ns). No fluxo padrão falta 0,228 ns num único endpoint. Em relação a `alu_eq_direto` (−3,470), o ganho é de 3,24 ns no fluxo padrão, com 445 LUTs a menos.

- **Piores caminhos:** todos começam no registrador da instrução, dentro do ciclo, e estão a ~0,05 ns uns dos outros. Com esforço máximo, terminam:
  - no próprio registrador da instrução (laço instrução → leitura do RF → comparador → mux do próximo PC → ROM → registrador);
  - na escrita do RF (instrução → RF → somador → RAM de dados → write-back).
- **Rota:** 70–77% do atraso. Não sobra um trecho de lógica dominante.
- **Onde fica o registrador da instrução:** dentro da `instruction_memory`, o Vivado só evitava a BRAM com `rom_style = "distributed"`. Essa versão saiu com ~40 LUTs a mais e ~0,5 ns pior nos dois fluxos (`busca_sincrona`). Com o registrador no `search`, a ROM continua combinacional (não pode virar BRAM) e o resultado volta ao do protótipo. O valor inicial (palavra 0, para a placa partir sem reset) vem de um `$readmemh` no próprio `search`, e o INIT foi conferido no netlist.
- **Bitstream na GUI:**
  - usar a estratégia `Performance_ExplorePostRoutePhysOpt` com `opt_design` em `ExploreWithRemap`; é o que o `-MaxEffort` reproduz;
  - o fluxo de projeto da GUI pode dar resultado um pouco diferente do script. Com margem de 0,008 ns, o run da GUI pode ficar levemente negativo;
  - nesse caso, rodar de novo com a diretiva do `place_design` em `AltSpreadLogic_high`. Outra opção é um XDC usado só na implementação, com `set_clock_uncertainty -setup 0.2 [get_clocks sys_clk_pin]`; aí o WNS real tem de ser conferido no design implementado, depois de `set_clock_uncertainty -setup 0 [get_clocks sys_clk_pin]`.
- **Próximas alavancas:** testadas logo abaixo, em "Busca de margem adicional".

## Busca de margem adicional (04/11/2026, RTL de `ir_search`)

Pior folga por família de caminho, com o Tcl de famílias adaptado ao registrador da instrução:

| Família | Padrão (ns) | Esforço máximo (ns) |
| :-- | --: | --: |
| próximo PC (instrução → RF → comparador → ROM → instrução) | −0,228 | +0,008 |
| load (instrução → endereço → RAM → RF) | +0,175 | +0,026 |
| ALU → RF (com leitura do RF) | +0,303 | +0,039 |
| deslocamento/decodificação → RF (sem somador; `alu_b` com fanout 105) | — | +0,110 |
| store (→ escrita da RAM) | +0,656 | +0,448 |
| MMIO | +1,980 | +1,666 |

- **Famílias empatadas:** com esforço máximo, as quatro principais ficam a 0,1 ns umas das outras e têm 70–85% de rota. Melhorar uma só rende no máximo a distância até a próxima.
- **Mudanças de RTL:** os experimentos E2, E3, E4 e P1 (tabela do histórico) mostram isso. Todo netlist novo muda o placement em ±0,2–0,5 ns, e nenhum ganhou nos dois fluxos.
- **Placement:** o core já está compacto, com 358 slices numa caixa de 560 a 630 (~60% de ocupação). Um Pblock renderia pouco.

Opções de ferramenta com o RTL de `ir_search`, todas no fluxo de esforço máximo (WNS com a restrição original de 10 ns):

| Variação | WNS (ns) |
| :-- | --: |
| `-MaxEffort` (base) | +0,008 |
| place `ExtraNetDelay_high` / `ExtraPostPlacementOpt` / `AltSpreadLogic_low` | +0,006 / +0,002 / +0,006 |
| place `AltSpreadLogic_high` | +0,053 |
| síntese `-flatten_hierarchy full` | +0,016 |
| síntese `-no_lc` | −0,039 |
| `phys_opt` e route `AggressiveExplore` | +0,004 |
| sobrerrestrição 0,2 ns (`Explore` / `AltSpreadLogic_high`) | +0,154 / +0,057 |
| sobrerrestrição 0,3 ns (`Explore` / `AltSpreadLogic_high` / `_medium` / `ExtraNetDelay_high`) | +0,053 / +0,205 / +0,072 / −0,015 |
| sobrerrestrição 0,4 ns / 0,5 ns | −0,057 / −0,219 |
| fluxo padrão com sobrerrestrição 0,3 ns | −0,504 |

Sobrerrestrição: `set_clock_uncertainty -setup X` durante opt/place/phys_opt/route, removido antes do relatório final.

- **Sem sobrerrestrição:** quase todas as variações terminam entre 0 e +0,05 ns, porque o `phys_opt` pós-route para quando o timing fecha.
- **Com sobrerrestrição de 0,2–0,3 ns:** a média sobe para ~+0,09 ns, mas a dispersão é de ±0,15 ns. Serve como "outra tentativa" se o run da GUI ficar levemente negativo; não é ganho garantido.

**Conclusão:** o RTL está no ponto de equilíbrio para 100 MHz. Ganho acima do ruído exigiria mexer no trecho comum a todas as famílias:
- a saída do registrador da instrução até o endereço do RF;
- a leitura do RF e a distribuição de `rs1`/`rs2`.

As opções conhecidas são:
- cópias do RF dedicadas ao comparador e ao somador de endereço (portas novas entre `decoder` e `execution`);
- registrar os operandos com bypass (equivale a um estágio de pipeline, descartado);
- clock de ~97–98 MHz via MMCM (último caso).

## Análise por família de caminho (04/11/2026, RTL de `alu_eq_direto`)

Medido com um Tcl próprio (implementação padrão + `get_timing_paths` agrupado por início/fim). Programa da placa: 390 instruções, então a ROM usa `pc[10:2]` (9 bits) e fica com 3 níveis (LUT6 → MUXF7 → rota → LUT6).

| Família | Pior slack (ns) | Observação |
| :-- | --: | :-- |
| load (leitura da RAM → register_file) | −3,470 | 14 níveis, 74% rota |
| register_file → register_file (passando pela leitura do RF) | −3,311 | o `rs1` chega ao somador quase junto com o imediato |
| próximo PC (desvios/saltos → PC) | −3,099 | 20 níveis: a comparação espera ~2,9 ns de decodificação da operação da ALU (subtração/seleção do operando B, fanout 104) |
| store (→ WE da RAM) | −2,547 | |
| MMIO (→ CE das saídas) | −1,797 | |

Orçamento do pior load, a partir da borda do clock: PC (fanout 191) + ROM até o bit de instrução 3,34 ns; distribuição + decodificação do imediato 2,38 ns; somador 0,73 ns; rota do endereço até as 512 células da RAM (fanout 525) 1,92 ns; RAMS64E + F7 + F8 0,65 ns; rota até a primeira LUT 1,23 ns; 4 LUTs (faixa, região, byte/sinal, write-back) 2,89 ns.

Dispersão física: RAM de dados em X2..30 / Y14..40 (128 SLICEM); ROM e lógica absorvida no `search` em X5..28 / Y13..59. Uso de RAM pelos programas atuais: ~100 B estáticos (`autoteste_placa`) e pilha com quadros de no máximo 64 B.

**Conclusão:** as três famílias principais estão a 0,4 ns uma da outra, então nenhuma mudança local isolada move o WNS. O trecho comum é o PC → ROM (3,3 ns). Os protótipos X1–X5 (tabela do histórico; diffs guardados fora do repositório) mostram três peças que só rendem juntas:

1. **Registrador de instrução:** a ROM é lida com o próximo PC e a instrução fica num registrador carregado na mesma borda do PC. Continua monociclo (uma instrução por ciclo, sem estágios, sem hazards); só muda onde fica o registrador da busca. Tira a ROM do início de todos os caminhos e a põe no fim do caminho do próximo PC.
2. **Comparador de desvio dedicado** (`rs1` × `rs2`): o próximo PC deixa de esperar a decodificação da ALU. Muda a convenção de desvio por `alu_lsb_o`.
3. **RAM de dados com 1 KiB:** fanout do endereço 128 em vez de 525 e sem o mux das 4 faixas. Exige profundidade separada para a DMEM e `link.ld` com 1 KiB.

As três peças viraram RTL em 04/11/2026 (plano `docs/planos/2026-11-04-busca-sincrona-100mhz.md`); resultado em `ir_search` / `ir_search_max` e no diagnóstico acima.

## Diagnóstico após `regiao_carry_sel` (04/11/2026)

- **Caminho crítico (load, −3,656 ns):** PC → IMEM (3 níveis) → imediato → 2 CARRY4 do somador `rs1 + imm` → `addr[11:2]` da LUTRAM (**fanout 516**, 1,6 ns de rota) → RAMS64E + MUXF7/MUXF8 → seleção de byte/sinal → write-back → register_file. 13,4 ns, 16 níveis, 72% roteamento.
- **Empatado (−3,598 ns):** caminho da ALU: IMEM → mux de operando → 8 CARRY4 (ADD/SLT de 32 bits) → mux de resultado → mux do PC/write-back → register_file. 22 níveis.
- O teto `regiao_rasa_teto` (decodificação mínima) não passou de −4,6 ns, então mexer mais na decodificação de região não rende.
- **Fanout (04/11):** o netlist mostra os bits 2–10 do PC com fanout ~190 (ROM da IMEM em LUTs) e `addr[9:2]` com fanout 516 (os 128 RAM256X1S da DMEM). Replicar o PC por atributo piorou (`fanout_pc50`) e o `phys_opt_design` ficou dentro do ruído (`fanout_physopt`): o atraso está nos ~15 trechos de roteamento de ~0,6–1 ns de lógica espalhada, não só nessas redes.
- Próximas alavancas, uma de cada vez: reduzir o fanout de `addr[11:2]` (a LUTRAM de 4 KiB são 512 células RAMS64E lendo o mesmo endereço) ou o mux de leitura (MUXF7/F8 + byte/sinal); encurtar a ALU (comparador SLT/SLTU dedicado ou mux de resultado mais raso); opções de ferramenta (`phys_opt_design`, `Explore`). Para 100 MHz: pipeline ou MMCM.

## Diagnóstico após `dmem_lutram` (03/11/2026)

- **Caminho crítico (load):** PC → IMEM (ROM em LUTs, 3 níveis) → leitura do register_file → somador de endereço (rs1 + imm, 5 LUTs) → endereço da DMEM (**fanout 641**) → LUTRAM + MUXF8 → seleção de byte/sinal (3 LUTs) → escrita no register_file. 17,0 ns, 15 níveis, 81% roteamento (~0,9 ns por rede).
- `search` caiu de 5.624 para 1.066 LUTs: o mux de leitura gigante da DMEM em FFs tinha sido absorvido ali pela otimização entre fronteiras.
- É o caminho intrínseco de um monociclo com memórias assíncronas: cada estágio já tem poucos níveis. Ajustes locais devem render ~1–2 ns; chegar a 100 MHz exige mudança de arquitetura (pipeline ou memória síncrona) ou um clock menor via MMCM.

## Diagnóstico após `addr_dedicado` (03/11/2026)

- **Caminho crítico:** PC → IMEM (3 níveis) → leitura do register_file (fanout 50) → somador `rs1 + imm` (7 CARRY4 até o bit 31) → decodificação de região na `data_memory` (`is_io_space` = `addr[31:28] == 4`, `ram_addr_valid` = `addr[31:12] == 0`; 3 LUTs, fanout 56) → mux RAM/MMIO + seleção de byte/sinal → write-back → register_file. 13,9 ns, 20 níveis, 70% roteamento.
- A leitura da LUTRAM usa só `addr[11:2]` (prontos antes); quem atrasa é a decodificação, que espera o carry até o bit 31.
- Próximas alavancas: decodificação de região mais rasa (muda o comportamento fora do mapa → decisão do usuário), opções de ferramenta (`phys_opt_design`, diretivas `Explore`), e, para 100 MHz, pipeline.

## Diagnóstico inicial (run da GUI, 31/10/2026)

- **Caminho crítico:** `search/pc_reg[3]` → `register_file` (porta de escrita, LUTRAM), 14 níveis de lógica (CARRY4, LUT6×5, MUXF7×2, MUXF8×2, RAMD32), atraso 14,7 ns, sendo **75% roteamento**.
- **32.839 flip-flops:** a `data_memory` (4 KiB) foi implementada em FFs (≈ 32.768 bits) em vez de RAM, porque o array `mem[0:MEM_DEPTH-1][0:3]` com leitura combinacional e escrita por faixa de byte não foi inferido como memória. Isso também espalha um mux enorme pelo chip e explica o roteamento dominante.
- Não alterado ainda: aguardando decisão do usuário sobre como atacar (ver skill, alavanca 1).

## Diagnóstico da referência (`base_selftest`, 31/10/2026)

- **WNS -12,1 ns → ~45 MHz.** Caminho crítico: PC → instruction_memory → decode/controle → ALU/data_memory → write-back → escrita no register_file; 18 níveis (LUT6×15, MUXF7×2), atraso 21,8 ns, **85% roteamento**.
- **Área por módulo:** `data_memory` 9.287 LUTs + **32.836 FFs** (a RAM de 4 KiB em flip-flops); `search` 5.624 LUTs (a IMEM de 1,2 KiB de código virou lógica/ROM em LUTs; a ALU foi absorvida aqui pela otimização entre fronteiras); `register_file` 264 LUTs (44 LUTRAM, inferido corretamente).
- **Conclusão:** as duas memórias implementadas como lógica espalham o circuito pelo chip, e o roteamento domina. Atacar a inferência da `data_memory` (e depois da IMEM) vem antes de qualquer ajuste fino de lógica.
