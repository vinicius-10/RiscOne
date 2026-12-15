# Clock por MMCM e medição da frequência (preparação do laboratório)
Data: 2026-12-13 · Status: concluído

## Objetivo e critério de pronto

Deixar pronto para o laboratório (teste 2 de `docs/analise_teste.md`): gerar bitstreams com o core
rodando em outra frequência (MMCM) e medir a frequência real do clock por um pino do PMOD. Hoje, sem
osciloscópio, a medição é feita com um ESP32-S3 como frequencímetro.

Pronto quando:
1. O programa `toggle_clock` gera em JA1 uma onda quadrada de **f_clk / 1000** (meio período = 500
   ciclos), conferido ciclo a ciclo no xsim por um testbench novo (`tb_toggle_clock`).
2. `scripts/bit_clock.ps1 -MHz <f> -App toggle_clock` gera o `.bit` com o MMCM e mostra a frequência
   real configurada e o WNS nessa frequência.
3. O sketch do ESP32-S3 mede JA1 e imprime f_pino e f_clk = 1000 × f_pino.
4. Na placa (hoje): 100 MHz direto (top_core, sem MMCM) → ~100 kHz no pino; MMCM a 10 e 20 MHz →
   ~10 e ~20 kHz (razões 10× e 5×); MMCM a 100 MHz → igual ao direto.

## Decisões (dúvida → escolha → motivo)

- Integração do build → **script de laboratório separado** (`scripts/bit_clock.ps1`), não opção no
  `synth.ps1` → não muda o contrato da extensão do VS Code. *(usuário, 2026-12-13)*
- ESP32-S3 → **Arduino IDE, core 3.x** (ESP-IDF 5 por baixo, driver `pulse_cnt`). *(usuário)*
- MMCM → primitiva `MMCME2_BASE` instanciada direto (o Clocking Wizard é IP e não entra no fluxo
  non-project); `top_core` **não muda**; o top novo envolve o `top_core` (como previsto em
  `analise_teste.md`: bitstreams de overclock ficam à parte do projeto principal).
- Frequência do pino → kHz, não MHz: o PCNT do ESP32 e os jumpers seguem bem dezenas/centenas de kHz;
  com 1000 ciclos por período a conta é direta (f_clk = 1000 × f_pino).
- Medição do pino → ESP32 conta bordas de subida numa janela de ~1 s medida pelo `esp_timer`
  (cristal de 40 MHz, dezenas de ppm: sobra para separar 10/20/100 MHz e dá ordem de grandeza do erro
  do oscilador da placa).

## Arquitetura

```text
top_core_mmcm (laboratorio, portas iguais às do top_core → usa o mesmo XDC)
├── MMCME2_BASE   clk (pino E3, 100 MHz) → CLKOUT0 = 100 × M / (D × O) MHz; CLKFBOUT → CLKFBIN direto
├── BUFG          CLKOUT0 → clk_core
└── top_core      clk = clk_core, CPU_RESETN = CPU_RESETN & locked (core em reset até o MMCM travar)
```

M, D e O são parâmetros do `top_core_mmcm`, escolhidos pelo `bit_clock.ps1` (busca com VCO em
600–1200 MHz e PFD em 10–450 MHz, faixas do Artix-7 -1; a DRC do Vivado confere) e passados por
`synth_design -generic`. O Vivado deriva o clock de CLKOUT0 do `create_clock` de 10 ns do XDC, então o
STA já sai na frequência nova.

## Interfaces

| Módulo | Porta | Dir | Largura/tipo | Descrição |
|--------|-------|-----|--------------|-----------|
| top_core_mmcm | (todas) | — | iguais às do top_core | mesmas do `top_core`, mesmo XDC |
| top_core_mmcm | parâmetros `MULT_F`, `DIVCLK`, `DIV_F` | — | real/int/real | M, D e O do MMCM |

Nenhuma interface existente muda.

## Controle

Não se aplica (sem mudança no `control_unit` nem nos packages).

## Temporização

- Só o bitstream de laboratório tem MMCM; o `top_core` e as medições de `docs/TIMING.md` não mudam.
- Com o MMCM, o clock do core passa por MMCM + BUFG (jitter e atraso de inserção diferentes do clock
  direto); o WNS a 100 MHz desse bitstream pode diferir um pouco do `top_core`. Registrar os dois.
- A 10 MHz o `display_hex` e qualquer atraso por software ficam 10× mais lentos (esperado).

## Verificação (testbench primeiro)

- `tb_toggle_clock` (novo, em `sim_1/new`): roda `toggle_clock` no `core`, mede os ciclos entre
  bordas de `io_out2_o[0]` e confere **500 ciclos em cada meio período** (várias bordas seguidas,
  depois da primeira); confere também que os bits 1–3 têm meio período de 1000/2000/4000 ciclos.
  Falha se nenhuma borda aparecer ou se o PC buscar X. Antes do programa existir, deve falhar por
  timeout (sem bordas).
- Linha nova no `$Tests` do `run_tb.ps1` e em `$Programs` (`tb_toggle_clock = 'toggle_clock'`).
- MMCM: não simulado (precisa da UNISIM); conferido no `timing.rpt` (período do clock derivado) e na
  placa pelo ESP32.

## Arquivos

| Arquivo | Mudança |
|---------|---------|
| `software/apps/toggle_clock/main.S` | novo: laço de 500 ciclos por meio período; JA1..JA4 = bits 0..3 de um contador; LEDs = contador >> 16 (pisca visível; 10× mais lento a 10 MHz) |
| `vivado/processador_riscV.srcs/sim_1/new/tb_toggle_clock.sv` | novo testbench |
| `scripts/run_tb.ps1` | `tb_toggle_clock` em `$Tests` e `$Programs` |
| `laboratorio/rtl/top_core_mmcm.sv` | novo top com MMCM (fora de `sources_1/new`: não entra no `.xpr` nem no `synth.ps1`) |
| `scripts/bit_clock.ps1` | novo: escolhe M/D/O, sintetiza+implementa `top_core_mmcm` com as fontes do `synth.ps1` + o top novo, gera `build/lab/<MHz>/top_core_mmcm.bit` e `resumo.txt` (freq. real, M/D/O, WNS); roda em segundo plano (minutos). O Tcl gerado separa as etapas (síntese → *ponto de inserção de debug* → implementação → bitstream) para o próximo plano acrescentar `-Ila` (ILA por `create_debug_core` depois da síntese + `write_debug_probes` → `.ltx`) sem reescrever o script; nesta etapa o ponto fica vazio e não há parâmetro `-Ila` |
| `laboratorio/esp32_frequencimetro/esp32_frequencimetro.ino` | novo sketch (PCNT no GPIO 4, janela de 1 s, imprime f_pino e f_clk) |
| `docs/DADOS_LABORATORIO.md` | seção nova "Teste prévio com ESP32-S3" (tabela: bitstream, f configurada, f medida, erro em ppm) e ligação JA1/GND |

Programar a placa: `programar_placa.ps1 -Bit <caminho>` (já existe). Bitstream de 100 MHz direto com o
`toggle_clock`: `trocar_programa.ps1 toggle_clock -Base <tag com dcp>` (sem refazer implementação).

## Passos de execução (ordem)

1. `toggle_clock/main.S` + `tb_toggle_clock` + `run_tb.ps1`; rodar `tb_toggle_clock` (e a suíte).
2. Sketch do ESP32 (você grava e liga: JA1 → GPIO 4, GND do PMOD (pino 5 ou 11) → GND do ESP32).
3. Bitstream 100 MHz direto via `trocar_programa` → primeira medição (valida o método).
4. `top_core_mmcm.sv` + `bit_clock.ps1`; gerar 10, 20 e 100 MHz em segundo plano.
5. Medir os três, preencher a tabela em `DADOS_LABORATORIO.md`.

## Ações do usuário no Vivado

Nenhuma obrigatória (tudo roda por script). Se quiser rodar o `tb_toggle_clock` na GUI: adicioná-lo como
*simulation source* (sem "Copy sources into project"). O `top_core_mmcm.sv` **não** vai para o `.xpr`.

## Documentação a atualizar

- `docs/DADOS_LABORATORIO.md` (acima); `CLAUDE.md`: uma linha sobre `bit_clock.ps1`/`laboratorio/`.
- `ESPEC_RV32I.md`, `DOCUMENTACAO_PROJETO.md`, `README.md`: não se aplica (core não muda).
- Contrato dos scripts: não muda (script novo não usado pela extensão).

## Próximo plano: teste 1 (ILA × simulação)

Fica num plano próprio em `docs/planos/`, na mesma branch `medicoes-laboratorio` (commits separados).
Não depende de instrumento do laboratório (roda a 100 MHz no `top_core` só com o notebook e a placa),
mas o usuário decidiu (2026-12-13) **fazê-lo no laboratório em 14/12/2026, depois do teste 2**, se o
teste 2 der certo, para ter as leituras de temperatura/tensão do teste 5 da mesma sessão. Por isso o
plano dele e o bitstream com ILA precisam ficar prontos **hoje (13/12), depois deste plano**; o teste 2
continua com prioridade. Se não der tempo, o teste 1 fica para casa (anotando o XADC do mesmo jeito).
Reaproveita a infraestrutura deste plano e serve também ao teste 2b (MMCM + ILA para localizar a
falha). Itens a planejar:

- `bit_clock.ps1 -Ila`: inserir a ILA (sinais do `DADOS_LABORATORIO.md` §3.1) e gerar `.bit` + `.ltx`;
  com e sem MMCM (100 MHz direto para o teste 1, frequência de falha para o 2b).
- CSV da simulação com os mesmos sinais e o mesmo gatilho (ex.: PC = 0 depois do reset) e script que
  compara o CSV da ILA com o do xsim ciclo a ciclo.
- Entradas iguais às da simulação: programa que não dependa de chaves/botões ou chaves num valor fixo
  anotado (o mesmo do testbench), senão as divergências não são do core.

## Execução (2026-12-13)

- `tb_toggle_clock` falhou por timeout com o programa provisório e passou com o `toggle_clock` (JA1 = 500 ciclos por meia-onda); suíte completa 13/13 PASS.
- Bitstreams gerados (`build/lab/<f>mhz_toggle_clock/`): 10 MHz (M10/D1/O100, WNS +79,870 ns), 20 MHz (O50, WNS +32,314 ns), 100 MHz (O10, WNS +0,105 ns). 100 MHz direto sem MMCM: `build/programa/toggle_clock/top_core.bit` (`trocar_programa -Run impl_35`).
- Desvios: (1) o Pblock do XDC aponta para `core_inst`, que no `top_core_mmcm` fica em `top_inst/core_inst`; o script reaplica o `add_cells_to_pblock` depois da síntese (o CRITICAL WARNING 12-1433 da leitura do XDC continua aparecendo e é esperado; o run de 20 MHz foi gerado antes da correção, sem Pblock, irrelevante nessa frequência). (2) Desempate do MMCM pelo VCO mais próximo de 1000 MHz em vez do maior (o maior caía no limite de 1200 MHz). (3) A base do 100 MHz direto é o `impl_35`, porque as bases de `synth.ps1 -SaveDcp` são anteriores ao RTL de ECALL/EBREAK.

- Varredura de overclock (pedido do usuário, mesmo dia; decisão: **mesmo roteamento** em vez de reimplementar
  por degrau): o `bit_clock.ps1` grava o checkpoint roteado, e `-Base <tag> -MHz <lista>` reabre esse checkpoint,
  troca só `CLKFBOUT_MULT_F`/`DIVCLK_DIVIDE`/`CLKOUT0_DIVIDE_F` na célula do MMCM, refaz o STA e grava o `.bit`
  (~20 s por degrau). Validado a 120 MHz: período derivado 8,333 ns, WNS −1,609 ns (base +0,105 ns a 100 MHz).
  Bases `base_autoteste_perifericos` e `base_toggle_clock`; degraus 100–200 MHz; caminhos em
  `DADOS_LABORATORIO.md` §4.2.

## Riscos e fora do escopo

- O ESP32 mede a frequência média, não a forma de onda nem o jitter (isso fica para o osciloscópio).
- Ligar só JA1 e GND (não ligar VCC do PMOD no ESP32); resistor de ~330 Ω em série no fio de sinal é
  recomendado (protege se o GPIO for configurado como saída por engano). Os dois lados são 3,3 V.
- Overclock (degraus acima de 100 MHz), ILA (próximo plano, acima) e modo contínuo do `autoteste_perifericos`: fora deste
  plano; o `bit_clock.ps1 -MHz` já serve para os degraus depois.
