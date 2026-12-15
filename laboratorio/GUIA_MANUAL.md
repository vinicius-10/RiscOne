# Testes de laboratório feitos à mão (ILA e MMCM)

Este guia explica o que os scripts `scripts/teste1_ila.ps1` e `scripts/bit_clock.ps1` fazem por dentro e como
repetir cada passo no Vivado sem eles. Os dados e roteiros de bancada estão em `docs/DADOS_LABORATORIO.md`
(§3: ILA; §4: overclock).

## 0. Pblock nos dois testes

O XDC do projeto (`Nexys-A7-100T-Master.xdc`) cria o `pb_core`, com o retângulo `SLICE_X8Y100:SLICE_X51Y144`
achado pela `busca_pblock.py` (WNS +0,269 ns no fluxo `maior_esforco`). O core tem nomes diferentes conforme o
top, e o XDC cobre os dois:

| Top | Caminho do core | Para que serve |
|-----|-----------------|----------------|
| `top_core` | `core_inst` | placa normal, `synth.ps1`, `trocar_programa` |
| `top_core_ila` | `top_inst/core_inst` | teste 1 (ILA) |
| `top_core_mmcm` | `top_inst/core_inst` | teste 2 (overclock) |

```tcl
add_cells_to_pblock [get_pblocks pb_core] [get_cells -quiet {core_inst top_inst/core_inst}]
```

O `-quiet` evita o erro do nome que não existe naquele top. A contrapartida é que um nome errado também passaria
calado, com o Pblock vazio. Por isso os dois scripts conferem, logo depois da síntese, se o Pblock tem células
(linha `pb_core: N celula(s)` no `vivado.log`). Na GUI, a mesma conferência é feita no Synthesized Design:

```tcl
llength [get_cells -of [get_pblocks pb_core]]
```

O resultado não pode ser 0. Também dá para ver o retângulo pela janela **Physical Constraints**.

A ILA e o MMCM ficam **fora** do Pblock, porque só o core está nele. Assim a ILA não disputa as fatias do core.

Fluxo de implementação: os dois scripts usam o `maior_esforco`, o mesmo com que o retângulo foi achado.

| Passo | Comando |
|-------|---------|
| 1 | `opt_design -directive Explore` |
| 2 | `place_design -directive Explore` |
| 3 | `phys_opt_design -directive Explore` |
| 4 | `route_design -directive Explore -tns_cleanup` |
| 5 | `phys_opt_design -directive Explore` |

Na GUI, isso é **Settings → Implementation**: escolha a *Strategy* e as diretivas de cada passo, ligue o
`phys_opt_design` *post-route* e ponha `-tns_cleanup` em *More Options* do `route_design`.

## 1. Teste 1: ILA comparada com o xsim

### 1.1 Onde está a ILA

A ILA é o IP `ila_teste1`, **instanciado no próprio `top_core_ila.sv`** (`ila_inst`), fora do `top_inst`, e por
isso fora do Pblock `pb_core`. As sondas são sinais internos do `core` que não saem por porta. O top os lê por
**referência hierárquica**, sem mudar o RTL do core:

```systemverilog
assign s_wb_data = top_inst.core_inst.write_back_data;   // sinal interno do core
...
ila_teste1 ila_inst (.clk(clk), .probe0(s_pc[31:1]), .probe1(s_instr), ...);
```

A síntese do Vivado aceita essa referência e liga a net interna à porta da ILA (foi testado antes de adotar).
No Hardware Manager as sondas aparecem com o nome da net do core mais `_orig` (`pc_orig`, `instruction_orig`,
`write_back_data_orig`…), e `s_rf_we` e `espera` com o nome do top.
A instância fica dentro de `` `ifdef SYNTHESIS ``: o xsim não conhece o IP, e o `tb_ila_ref` compila o mesmo
`top_core_ila.sv` sem a ILA.

O `-Bit` do script **só gera o IP** (não insere nada na netlist). Ele roda `create_ip -name ila`, ajusta a
configuração, roda `generate_target` e `synth_ip` (síntese fora de contexto). O resultado fica em
`build/lab/teste1_ila/ip/ila_teste1/` e é refeito só quando a configuração muda. Configuração:

| Parâmetro | Valor |
|-----------|-------|
| Number of probes | 11 |
| Sample data depth | 8192 |
| Input pipe stages | 2 (2 FFs antes da ILA: folga de timing) |
| Trigger in / out | desligados |
| Larguras | probe0 31, probe1 32, probe2 1, probe3 32, probe4 1, probe5 32, probe6 1, probe7 1, probe8 32, probe9 1, probe10 2 |

As sondas (ordem dos probes = `sondas.txt`; os nomes são as colunas do `xsim_ref.csv`):

| Probe | Sonda | Sinal no core | Observação |
|-------|-------|---------------|------------|
| 0 | `pc` | `pc[31:1]` | o bit 0 é sempre 0, então a sonda vale PC ÷ 2 |
| 1 | `instr` | `instruction` | instrução registrada no `search` |
| 2 | `rf_we` | `register_write_enable && rd != 0` | escrita efetiva no banco |
| 3 | `wb_data` | `write_back_data` | |
| 4 | `mem_we` | `data_memory_write_enable` | |
| 5 | `rs2` | `rs2_data` | |
| 6 | `espera` | `espera` (do top) | gatilho = 0 |
| 7 | `taken` | `branch_taken` | |
| 8 | `mem_addr` | `data_memory_addr` | |
| 9 | `mem_io` | `data_memory_addr_io` | região MMIO |
| 10 | `mem_width` | `data_memory_width` | 0 byte, 1 half, 2 word |

O `top_core_ila.sv` também acrescenta ao `top_core` o **portão de partida** (`espera`). Depois de programar, o
core fica em reset (PC = 0) até o CPU_RESET ser apertado e solto, mais 2^21 ciclos (~21 ms) para o botão
assentar. Assim dá tempo de armar a ILA antes de o programa começar, e o ciclo 0 da captura é o ciclo 0 do xsim.

### 1.2 Passo a passo na GUI

1. **IP da ILA:** *IP Catalog* → *Debug & Verification* → *Debug* → **ILA (Integrated Logic Analyzer)**.
   - *Component Name* = `ila_teste1` (o nome usado no `top_core_ila.sv`).
   - Aba *General Options*: *Number of Probes* 11, *Sample Data Depth* 8192, *Input Pipe Stages* 2,
     *Trigger In/Out* desligados.
   - Aba *Probe_Ports*: as larguras da tabela acima.
   - **OK → Generate** (*Out of context per IP*).
   - Alternativa: depois de um `-Bit`, **Add Sources → Add or create design sources** com o
     `build/lab/teste1_ila/ip/ila_teste1/ila_teste1.xci` (sem "Copy sources into project"). Mas o `.xci` fica em
     `build/`, que o script apaga e refaz quando muda a configuração.
2. **Top:** em *Sources*, clique com o botão direito em `top_core_ila` → **Set as Top**.
   - Os `.mem` usados são os de `sources_1/imports/new`. Instale o programa certo antes, com
     `build_sw.ps1 autoteste_perifericos -Install`, ou o xsim de referência não vai bater.
3. **Run Synthesis → Open Synthesized Design.** Confira o Pblock, como na §0, e que existe a célula `ila_inst`.
   Não precisa de *Set Up Debug* nem de *Mark Debug*: a ILA já está no RTL.
4. **Run Implementation → Generate Bitstream.** O Vivado grava o `.bit` e o `.ltx` em
   `vivado/processador_riscV.runs/impl_1/`.
5. Confira o WNS no *Timing Summary*. Ele precisa ser ≥ 0, senão a ILA pode amostrar valores errados. Com as
   11 sondas o script mediu +0,143 ns (15/12/2026, fluxo `maior_esforco`).
6. **Captura e comparação:** siga a §3.1 do `DADOS_LABORATORIO.md` ("Captura pela GUI"). Em resumo:
   - Program Device com `.bit` + `.ltx`;
   - gatilho `espera == 0` (ou também `pc_orig` = PC ÷ 2);
   - posição 16 ou 1024;
   - Run Trigger, apertar o CPU_RESET;
   - Export ILA Data em CSV;
   - `teste1_ila.ps1 -Comparar <csv>`.
7. **Referência do xsim.** `teste1_ila.ps1 -Sim` roda o `laboratorio/sim/tb_ila_ref.sv`, que grava as mesmas sondas
   a cada ciclo a partir do 1º ciclo após o reset. O comparador acha no CSV da ILA a linha `TRIGGER = 1`, alinha
   pelo PC e compara ciclo a ciclo.
8. Volte o top para `top_core` (**Set as Top**) quando terminar e desabilite o IP `ila_teste1` se ele atrapalhar
   o fluxo normal. O `trocar_programa -Run` usa as runs da GUI.

O script faz os passos 1 a 5 numa sessão do Vivado sem projeto, a partir do `build/lab/teste1_ila/run.tcl`, que dá
para abrir e ler. Ele não usa o `.xpr` e não grava nada no XDC.

## 2. Teste 2: troca de frequência com o MMCM

### 2.1 O caminho do clock

```text
pino E3 (100 MHz) → IBUF → MMCM CLKIN1
                           VCO = 100 · MULT_F / DIVCLK          (precisa ficar dentro da faixa do VCO)
                           CLKOUT0 = VCO / DIV_F  → BUFG → clk do core (top_inst)
                           LOCKED ─┐
CPU_RESETN ────────────────────────AND→ top_core (o core fica em reset até o MMCM travar)
```

Fórmula: **f = 100 MHz · MULT_F / (DIVCLK · DIV_F)**

| Parâmetro | Nome no MMCME2 | Faixa (xc7a100t −1) |
|-----------|----------------|---------------------|
| `MULT_F` | `CLKFBOUT_MULT_F` | 2,000 a 64,000 em passos de 0,125 |
| `DIVCLK` | `DIVCLK_DIVIDE` | inteiro |
| `DIV_F` | `CLKOUT0_DIVIDE_F` | 1,000 a 128,000 em passos de 0,125 |

Limites usados pelo script, a conferir na DS181 (Artix-7 *Data Sheet*, tabela "MMCM Switching Characteristics"):

| Grandeza | Faixa |
|----------|-------|
| VCO | 600 a 1200 MHz |
| Frequência no comparador de fase (PFD), 100/DIVCLK | 10 a 450 MHz |

O script testa todas as combinações dentro desses limites e fica com a de menor erro. No empate, prefere o VCO mais
perto de 1000 MHz. Exemplos (`bit_clock.ps1 -MHz <f> -Calc` mostra sem rodar o Vivado):

| Pedido | MULT_F | DIVCLK | DIV_F | VCO |
|--------|--------|--------|-------|-----|
| 20 MHz | 10,000 | 1 | 50,000 | 1000 MHz |
| 100 MHz | 10,000 | 1 | 10,000 | 1000 MHz |
| 110 MHz | 49,500 | 5 | 9,000 | 990 MHz |
| 120 MHz | 50,250 | 5 | 8,375 | 1005 MHz |
| 150 MHz | 19,875 | 2 | 6,625 | 993,8 MHz |

**Timing:** o XDC só tem o `create_clock` de 10 ns no pino. O Vivado propaga esse clock pelo MMCM e cria sozinho
o clock gerado em CLKOUT0, com o período que vem dos atributos. O STA passa a analisar o core nesse período, sem
nenhuma constraint nova.

### 2.2 Gerar a base à mão (GUI)

1. *Sources*: em `top_core_mmcm` (hoje *AutoDisabled* no `.xpr`) → botão direito → **Enable File** → **Set as Top**.
2. **Settings → General → Generics/Parameters:** defina `MULT_F`, `DIVCLK` e `DIV_F`, por exemplo `MULT_F = 10.0`,
   `DIVCLK = 1`, `DIV_F = 10.0` para 100 MHz. Sem isso valem os padrões do módulo, que dão os mesmos 100 MHz.
   No script, a mesma coisa é `synth_design -generic MULT_F=... -generic DIVCLK=... -generic DIV_F=...`.
3. Run Synthesis → confira o Pblock (§0) → Run Implementation.
4. *Timing Summary*: em *Clock Summary*, o clock de CLKOUT0 aparece com o período novo. O WNS do core é o WNS desse
   clock.
5. Generate Bitstream.
6. Volte o top para `top_core` e desabilite de novo o `top_core_mmcm`, se quiser.

### 2.3 A varredura: mesma placa e mesmo roteamento, só o MMCM muda

`MULT_F`, `DIVCLK` e `DIV_F` não mudam lógica nenhuma. São **bits de configuração da célula do MMCM**, que o
bitstream grava no bloco. Por isso dá para pegar o projeto já roteado e trocar só esses atributos: o
posicionamento e o roteamento do core ficam idênticos em todos os degraus. Assim a única variável do teste é a
frequência; não é outro roteamento com outro caminho crítico.

À mão, no Tcl Console do Vivado:

```tcl
open_checkpoint D:/valuc/tcc/processador_riscV/build/lab/base_toggle_clock/top_core_mmcm_routed.dcp
set mmcm [get_cells -hierarchical -filter {REF_NAME =~ MMCME2*}]
set_property -dict {CLKFBOUT_MULT_F 49.500 DIVCLK_DIVIDE 5 CLKOUT0_DIVIDE_F 9.000} $mmcm   ;# 110 MHz
report_timing_summary -max_paths 10 -file timing_110.rpt   ;# STA de novo no período novo
write_bitstream -force top_core_mmcm_110.bit
```

Pela GUI, o equivalente é:
- **File → Checkpoint → Open**;
- selecionar a célula do MMCM no *Netlist* e editar os três atributos na janela *Cell Properties*;
- **Report Timing Summary**;
- **Generate Bitstream**.

O `bit_clock.ps1 -Base <tag> -MHz 105,110,...` faz isso para cada frequência numa sessão só, cerca de 20 s por
degrau, e junta os WNS em `varredura.txt`.

O que se mede na bancada:

| Medida | Origem |
|--------|--------|
| Frequência real | `toggle_clock` (JA1 = f/1000), com frequencímetro ou osciloscópio |
| Se o core ainda acerta | `autoteste_perifericos`: LEDs/7 segmentos de OK ou falha |
| Previsão do STA | Fmax = 1000/(período − WNS) |

O STA usa o pior caso de processo, tensão e temperatura, então a placa costuma passar bem além da Fmax prevista.
Achar essa margem é o objetivo do teste.
