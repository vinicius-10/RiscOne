# Dados dos testes em laboratório

> Criado em 2026-12-07. Folha de coleta dos testes escolhidos em [analise_teste.md](analise_teste.md):
> **teste 5** (condições ambiente, em toda sessão), **teste 1** (ILA × simulação) e **teste 2** (overclock com
> osciloscópio + ILA + STA). Preencher durante as sessões; o que estiver entre `< >` é para substituir.
> Etapa correspondente no roadmap: "Testes em laboratório".

## 0. Planejamento

| Item | Valor |
|------|-------|
| Conversa com o orientador | whatssap |
| Decisão (fazer ou não) | sim |
| Data(s) das sessões de medição | 16/12/2026 |
| Laboratório / bancada | `<sala, bancada>` |

## 1. Instrumentação

### 1.1 Instrumentos disponíveis

Anotar fabricante, modelo e a especificação que importa (está na etiqueta ou no manual).

| Instrumento | Tem? | Modelo | Especificação que importa | Valor | Observação |
|-------------|------|--------|---------------------------|-------|------------|
| Osciloscópio | `<s/n>` | `< >` | Banda (≥ 100 MHz), taxa de amostragem, nº de canais | `< >` | Pontas do próprio laboratório: anotar a atenuação (×1/×10) e se há terra curto (mola) |
| Termômetro / multímetro com termopar | `<s/n>` | `< >` | Resolução (°C) | `< >` | Temperatura ambiente |
| Fonte de alimentação | sim | - | tensão x corrente  | 5V e 2A | Fonte externa par eliminar qualquer restrição de potencia da usb |

O Vivado (Hardware Manager) roda no notebook próprio, com o cabo USB da placa.

### 1.2 Condições ambiente e da placa

| Item | Valor |
|------|-------|
| Data e hora | `< >` |
| Temperatura ambiente (°C) | `< >` |
| Ar-condicionado ligado? | `<s/n>` |
| Alimentação da placa | fonte externa |
| Placa | Nexys A7-100T, nº de série `< >` |


## 2. Teste: condições de cada sessão (repetir em toda sessão)

Ler o XADC pelo Hardware Manager. Antes de ler, deixar a placa ligada alguns minutos para estabilizar.

| Sessão | Data/hora | Momento | Bitstream / frequência | Ligada há (min) | T. ambiente (°C) | T. chip XADC (°C) | VCCINT (V) | VCCAUX (V) | Observação |
|--------|-----------|---------|------------------------|-----------------|------------------|-------------------|------------|------------|------------|
| `< >` | `< >` | antes (core parado/reset) | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| `< >` | `< >` | durante | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| `< >` | `< >` | depois | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |

Referência: o *Report Power* do Vivado estima junção de 25,6 °C com 25 °C de ambiente.

## 3. Teste 1: ILA × simulação (ciclo a ciclo)

Plano: [planos/2026-12-13-teste1-ila.md](planos/2026-12-13-teste1-ila.md). Script: `scripts/teste1_ila.ps1`
(só de laboratório). Tudo fica em `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\`.

**Como funciona.** O bitstream usa o top de laboratório `laboratorio/rtl/top_core_ila.sv`. Depois de gravar, o
core fica parado em PC = 0. Ele só parte quando o **CPU_RESET** é apertado e solto (com ~21 ms de filtro contra
repique). A ILA, armada antes, dispara no 1º ciclo do programa (`espera` = 0). A simulação (`tb_ila_ref`) grava
os mesmos sinais desde esse mesmo ciclo. RF e RAM só voltam ao estado inicial quando a placa é gravada, por isso
**grave a placa de novo antes de cada captura** (o `-Capturar` já faz isso).

**Condições (as mesmas da simulação):** todas as chaves para baixo (0), nenhum botão além do CPU_RESET e nada
ligado no PMOD JA.

### 3.1 Configuração

| Item | Valor |
|------|-------|
| Commit do RTL | c1cda70 (o RTL do core não mudou; está no `resumo.txt`) |
| Programa na IMEM | `autoteste_perifericos` |
| Clock | 100 MHz direto (sem MMCM); core no Pblock `pb_core` (`SLICE_X8Y100:SLICE_X51Y144`, desde 14/12/2026), ILA fora |
| Sinais na ILA | IP `ila_teste1` instanciado no `top_core_ila.sv` (desde 15/12/2026; antes era inserida depois da síntese). 11 sondas, 167 bits: PC (31 bits), instrução registrada (32), escrita no RF (`we && rd != 0`), dado do write-back (32), escrita na DMEM, `rs2` (32), `espera`, `branch_taken`, endereço da DMEM (32), região MMIO, largura da DMEM (2) |
| Profundidade da ILA (amostras) | 8192 |
| Recursos (core + ILA, do `resumo.txt`) | 3697 LUTs, 3429 FFs, 37,5 BRAM (as BRAM são todas da ILA) |
| WNS do bitstream de debug | +0,143 ns, WHS +0,025 ns (fluxo `maior_esforco`, 15/12/2026, 11 sondas). Antes: 7 sondas inseridas depois da síntese +0,122 ns (14/12, mesmo Pblock; bitstream guardado em `build\lab\_ila_sondas_reduzidas\`) e +0,062 ns com o Pblock antigo `X4Y100:X39Y149`; todas as sondas com o Pblock antigo e inserção pós-síntese davam −0,319 ns |
| Bitstream | `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.bit` |
| Sondas (Debug probes file) | `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.ltx` |
| Referência do xsim | `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\sim\xsim_ref.csv` (200 000 ciclos) |

#### Preparar (em casa, já feito em 13/12/2026; bitstream refeito em 15/12/2026 com a ILA no RTL e todas as sondas)

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Bit    # ~10 min: .bit, .ltx, sondas.txt, resumo.txt
powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Sim    # ~1 min: sim\xsim_ref.csv
```

#### Captura pelo script

O script grava a placa, arma a ILA e escreve `>>> ILA ARMADA`. Nessa hora, aperte e solte o CPU_RESET. Ele baixa
os dados, salva `capturas\<nome>.csv` e compara com o xsim (`capturas\<nome>_comparacao.txt`).

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Capturar                 # captura 1: início
powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Capturar -Pc 0x48         # captura 2: stress_critico
powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Capturar -Pc 0xbb4        # captura 3: 2ª rodada (varredura do PMOD)
```

Códigos de saída: 0 = sem divergências, 1 = há divergências, 2 = erro, 3 = placa não encontrada, 4 = a ILA não
disparou (o CPU_RESET não foi apertado em 5 min).

#### Captura pela GUI (Hardware Manager)

1. Ligue a placa e conecte o USB. Coloque as chaves em 0 e deixe nada no JA.
2. No Vivado: **Flow → Open Hardware Manager → Open Target → Auto Connect**.
3. **Program Device** (clique com o botão direito em `xc7a100t_0`):
   - *Bitstream file*: `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.bit`
   - *Debug probes file*: `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\top_core_ila.ltx`
   - Clique em **Program**. A janela `hw_ila_1` abre sozinha.
4. Na aba **Settings** da `hw_ila_1`, configure:
   - *Trigger mode* = BASIC_ONLY;
   - *Capture mode* = ALWAYS;
   - *Data depth* = 8192;
   - *Trigger position in window* = 16 (início) ou 1024 (gatilho por PC).
5. No **Trigger Setup**, clique em **+** e adicione `espera` com `==` e o valor `0` (binário, `[B]`).
   - Para o gatilho por PC, adicione também `pc_orig` (é o PC; ver a tabela de valores abaixo) com `==`.
   - Deixe *Trigger condition* = **AND (Global AND)**.
6. Clique em **Run Trigger** (▶). O status muda para *Waiting for Trigger*.
7. Aperte e solte o **CPU_RESET**. Depois de ~21 ms o status fica *Full* e a forma de onda aparece.
8. Exporte com **File → Export → Export ILA Data…**:
   - *Format* = **CSV**;
   - pasta `D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas`;
   - nome `gui_inicio.csv`, por exemplo.
9. Compare:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\teste1_ila.ps1 -Comparar D:\valuc\tcc\processador_riscV\build\lab\teste1_ila\capturas\gui_inicio.csv
   ```
   Para um gatilho por PC, some `-Pc 0x48` (o mesmo PC).
10. Para a próxima captura, volte ao passo 3 (**Program Device** de novo).

Na forma de onda as sondas têm o nome da net do core mais `_orig` (`pc_orig`, `instruction_orig`,
`write_back_data_orig`, `data_memory_addr_orig`…); `s_rf_we` e `espera` vêm do top. O script remonta os bits pelo
`.ltx` e pelo `sondas.txt`.

Valor da sonda de PC no gatilho pela GUI: a sonda `pc_orig[31:1]` guarda os bits 31..1 do PC (o bit 0 é sempre 0 e a síntese o remove), então digite **PC ÷ 2** em hexadecimal: `0x48` → `24`, `0xbb4` → `5DA`. Os valores de PC no relatório de divergências também saem nessa escala.

### 3.2 Capturas

Uma linha por captura. Os arquivos ficam em `build\lab\teste1_ila\capturas\`. Todas são comparadas com o mesmo
`sim\xsim_ref.csv`. O 1º ciclo do programa é o ciclo 0.

| # | Gatilho | Trecho do programa | 1ª vez no xsim (ciclo) | Amostras | Arquivo CSV (ILA) | Ciclos comparados | Divergências | Observação |
|---|---------|--------------------|------------------------|----------|-------------------|-------------------|--------------|------------|
| 1 | `espera` = 0 (partida, PC = 0) | `_start`, `main`, `run_tests`, `fib`, `stress_critico` (ciclo 3003), `espera` | 0 | 8192 | `inicio.csv` | `< >` | `< >` | script |
| 1b | idem, pela GUI | idem | 0 | 8192 | `gui_inicio.csv` | `< >` | `< >` | GUI |
| 2 | PC = `0x48` (`stress_critico`, vetores do caminho crítico) | `stress_critico` | 3003 | 8192 | `pc_48.csv` | `< >` | `< >` | |
| 3 | PC = `0xbb4` (2ª rodada: lê o PMOD) | laço principal / MMIO | 99811 | 8192 | `pc_bb4.csv` | `< >` | `< >` | |

**Resultado esperado:** zero divergências em todas as capturas.

## 4. Teste 2: overclock com osciloscópio + ILA + STA

### 4.1 Referência do STA

| Item | Valor |
|------|-------|
| Commit do RTL | `< >` |
| WNS a 100 MHz (bitstream sem ILA) | `< >` |
| Fmax do STA = 1000 / (10 − WNS) | `< >` MHz |
| Pior família de caminho (`familias.tcl`) | `< >` |
| Grupo do `autoteste_perifericos` que exercita essa família | `<12–15>` |

### 4.2 Varredura de frequência (bitstreams sem ILA)

Em cada degrau: medir a frequência real com o programa de toggle (osciloscópio), carregar o
`autoteste_perifericos`, ligar o modo contínuo (BTNU) e deixar rodar um tempo fixo. Anotar as
condições do teste 5 junto.

| Degrau | Freq. configurada no MMCM (MHz) | Freq. medida no toggle (MHz) | WNS do STA nessa freq. | Tempo em modo contínuo (min) | Rodadas | Erros | Primeiro grupo que falhou | T. chip XADC (°C) | Observação |
|--------|-------------------------------|------------------------------|------------------------|------------------------------|---------|-------|---------------------------|-------------------|------------|
| 1 | 100 | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | referência |
| 2 | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| 3 | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| 4 | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| … | | | | | | | | | |

Programa de toggle (`toggle_clock`): frequência do clock = 1000 × frequência do pino JA1 (meio período de
500 ciclos; JA2/JA3/JA4 = f_clk / 2000, 4000, 8000).

#### Bitstreams preparados (14/12/2026, Pblock `SLICE_X8Y100:SLICE_X51Y144`)

Refeitos em 14/12/2026 com o Pblock novo e o fluxo `maior_esforco` (o mesmo da busca do Pblock). Neste top
(com MMCM) o resultado ficou **pior** que o do Pblock antigo: WNS a 100 MHz de +0,041 ns, contra +0,105 ns
com `X4Y100:X39Y149` e o fluxo padrão. Com o Pblock novo, os fluxos `padrao` e `extra_timing` nem fecham
(−0,218 e −0,209 ns). Os bitstreams antigos (13/12/2026, com as varreduras) estão guardados em
`build\lab\_pblock_antigo\base_<app>\`, com os mesmos nomes de pasta.

Todos os degraus são **o mesmo circuito físico**: cada programa foi implementado uma vez a 100 MHz
(`bit_clock.ps1 -MHz 100 -App <app> -Tag base_<app>`) e, em cada degrau, só os parâmetros do MMCM mudam
no checkpoint roteado (`bit_clock.ps1 -Base base_<app> -MHz <lista>`), sem novo posicionamento nem
roteamento. O WNS abaixo é o STA desse mesmo roteamento na frequência do degrau (igual nos dois
programas); a tabela completa (MMCM, TNS) fica em `build\lab\base_<app>\varredura.txt`.

| f (MHz) | WNS do STA (ns) | `toggle_clock` (medir a frequência) | `autoteste_perifericos` (modo contínuo) |
|---|---|---|---|
| 100 | +0,041 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\100mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\100mhz\top_core_mmcm.bit |
| 105 | −0,484 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\105mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\105mhz\top_core_mmcm.bit |
| 110 | −0,917 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\110mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\110mhz\top_core_mmcm.bit |
| 115 | −1,272 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\115mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\115mhz\top_core_mmcm.bit |
| 120 | −1,672 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\120mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\120mhz\top_core_mmcm.bit |
| 130 | −2,312 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\130mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\130mhz\top_core_mmcm.bit |
| 140 | −2,860 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\140mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\140mhz\top_core_mmcm.bit |
| 150 | −3,297 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\150mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\150mhz\top_core_mmcm.bit |
| 160 | −3,704 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\160mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\160mhz\top_core_mmcm.bit |
| 170 | −4,116 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\170mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\170mhz\top_core_mmcm.bit |
| 180 | −4,445 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\180mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\180mhz\top_core_mmcm.bit |
| 190 | −4,735 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\190mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\190mhz\top_core_mmcm.bit |
| 200 | −4,952 | D:\valuc\tcc\processador_riscV\build\lab\base_toggle_clock\200mhz\top_core_mmcm.bit | D:\valuc\tcc\processador_riscV\build\lab\base_autoteste_perifericos\200mhz\top_core_mmcm.bit |

Para gravar cada um basta trocar o *CAMINHO*:

>powershell -ExecutionPolicy Bypass -File D:\valuc\tcc\processador_riscV\scripts\programar_placa.ps1 -Bit *CAMINHO*

Roteiro sugerido:
1. **Degraus grossos:** 100 → 110 → 120 → 130 → … em cada um, `toggle_clock` (anotar a frequência) e depois
   `autoteste_perifericos`: esperar `End PASS`, apertar **BTNU** (modo contínuo) e deixar rodar o tempo fixo;
   o display vai sozinho para a página 3 (rodadas e erros, hex; BTND para, BTNL/BTNR troca de página, página 0 = primeiro grupo que falhou). Chaves todas em 0 e nada ligado nas linhas JA7–JA10
   (o grupo 16 espera `1111`); o fio do ESP32 no JA1 pode ficar.
2. **Primeiro degrau com erro** (ou travado/sem `End PASS`): refinar entre ele e o anterior em passos de 2 a 5 MHz,
   gerando na hora (~20 s por degrau, só precisa do Vivado no notebook), por exemplo:

   >powershell -ExecutionPolicy Bypass -File D:\valuc\tcc\processador_riscV\scripts\bit_clock.ps1 -Base base_autoteste_perifericos -MHz 132,134,136,138

   (o mesmo com `-Base base_toggle_clock` para medir a frequência; saída em `build\lab\base_<app>\<f>mhz\`).
3. Numa frequência em que o core falha, o `toggle_clock` também pode falhar: aí a frequência vale pelo MMCM
   configurado (já confirmado no §4.4), não pela medida.

O STA a ~101 MHz é o pior caso (silício lento, junção quente, tensão mínima); em temperatura ambiente o chip
deve passar bem acima disso. O limite do MMCM/BUFG no Artix-7 -1 (centenas de MHz) fica muito acima de
onde a lógica do core falha, então ele não limita a varredura.

| Resultado | Valor |
|-----------|-------|
| Maior frequência sem erros | `< >` MHz |
| Primeira frequência com erros | `< >` MHz |
| Margem sobre a Fmax do STA | `< >` % |

### 4.3 Localização da falha (bitstream com ILA, na primeira frequência com erros)

| Item | Valor |
|------|-------|
| Frequência | `< >` MHz |
| WNS do bitstream com ILA | `< >` |
| Gatilho usado | `<ex.: escrita de erro / PC do grupo que falhou>` |
| Instrução que divergiu primeiro | `< >` |
| Sinal que divergiu (esperado × lido) | `< >` |
| Família de caminho correspondente | `< >` |
| Coincide com a pior família do STA? | `<sim/não>` |
| Arquivo CSV da captura | `< >` |

## 4.4 Teste prévio: frequência do clock com ESP32-S3 (em casa, antes do laboratório)

Plano: [planos/2026-12-13-clock-mmcm-laboratorio.md](planos/2026-12-13-clock-mmcm-laboratorio.md).
Confere que o MMCM muda mesmo o clock e valida o método antes do osciloscópio.

- Programa `toggle_clock`: JA1 = f_clk / 1000 (meio período de 500 ciclos, conferido no `tb_toggle_clock`);
  JA2/JA3/JA4 = f_clk / 2000, 4000, 8000; LEDs = contador ≫ 16 (o LED0 pisca a cada 0,33 s a 100 MHz).
- Frequencímetro: `laboratorio/esp32_frequencimetro/esp32_frequencimetro.ino` (Arduino, core esp32 3.x,
  Serial a 115200). Ligação: **JA1 (pino 1) → 330 Ω → GPIO 4** e **GND do PMOD (pino 5 ou 11) → GND**;
  não ligar o VCC do PMOD.
- Bitstreams (gravar com `.\scripts\programar_placa.ps1 -Bit <arquivo>`):
  - 100 MHz direto (sem MMCM): `build/programa/toggle_clock/top_core.bit`
    (`trocar_programa.ps1 toggle_clock -Run impl_35`).
  - Com MMCM: `build/lab/<f>mhz_toggle_clock/top_core_mmcm.bit` (`bit_clock.ps1 -MHz <f>`; o `resumo.txt`
    ao lado tem o MMCM, a frequência configurada e o WNS).

caminhos absolutos dos Bitstream testado
| # | caminho |
|---|---------------|
| 1 | D:\valuc\tcc\processador_riscV\build\programa\toggle_clock\top_core.bit |
| 2 | D:\valuc\tcc\processador_riscV\build\lab\10mhz_toggle_clock\top_core_mmcm.bit |
| 3 | D:\valuc\tcc\processador_riscV\build\lab\20mhz_toggle_clock\top_core_mmcm.bit |
| 4 | D:\valuc\tcc\processador_riscV\build\lab\100mhz_toggle_clock\top_core_mmcm.bit |

para gravar cada um basta trocar o *CAMINHO* para cada um:

>powershell -ExecutionPolicy Bypass -File D:\valuc\tcc\processador_riscV\scripts\programar_placa.ps1 -Bit *CAMINHO*


| # | Data/hora | Bitstream | f configurada (MHz) | WNS do STA (ns) | f_pino ESP32, média (Hz) | f_clk medida (MHz) | Desvio (ppm) | Janela da média (s) | LED0 (período a olho) | Observação |
|---|-----------|-----------|---------------------|-----------------|--------------------------|--------------------|--------------|---------------------|-----------------------|------------|
| 1 | 13/12-12:10 | 100 MHz direto | 100 | 0.125 | 99999.000 | 99.99900 | -12 | 100 | ~0.66 s | referência do método |
| 2 | 13/12-12:20 | MMCM 10 MHz | 10 | 79.870 | 9999.990 | 9.99987 | -13 | 100 | ~6.5 s |  |
| 3 | 13/12-12:35 | MMCM 20 MHz | 20 | 32.314 | 20000.00 | 19.99973 | -13 | 100 | ~3.3 s | |
| 4 | 13/12-12:40 | MMCM 100 MHz | 100 | 0.105 | 99998.800 | 99.99867 | -13 | 100 | ~0.66 s | comparar com a #1 |

Esperado: #2 e #3 com razões de 10× e 5× em relação à #1; #4 igual à #1 (mesmo oscilador da placa, o MMCM
com divisão inteira não muda a frequência média). O desvio em ppm é o do oscilador da placa somado ao do
cristal do ESP32; para separar os dois, comparar com o osciloscópio no laboratório.

Conclusão (13/12/2026): o clock chega ao pino de saída e muda com o MMCM como configurado. As razões 10× e 5×
se confirmam, e o #4 bate com o #1. O desvio é o mesmo nos quatro testes (−12 a −13 ppm), então ele vem dos
osciladores (placa + ESP32) e não do MMCM. Método validado para o laboratório.

## 5. Arquivos e fotos

| Arquivo | Conteúdo | Sessão |
|---------|----------|--------|
| `< >` | `< >` | `< >` |
