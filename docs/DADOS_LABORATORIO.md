# Dados dos testes em laboratório

> Criado em 2026-12-07. Folha de coleta dos testes escolhidos em [analise_teste.md](analise_teste.md):
> **teste 5** (condições ambiente, em toda sessão), **teste 1** (ILA × simulação) e **teste 2** (overclock com
> osciloscópio + ILA + STA). Preencher durante as sessões; o que estiver entre `< >` é para substituir.
> Etapa correspondente no roadmap: "Testes em laboratório".

## 0. Planejamento

| Item | Valor |
|------|-------|
| Conversa com o orientador | Quarta, 09/12/2026 |
| Decisão (fazer ou não) | `<sim/não>` |
| Data da sessão 0 (reconhecimento) | `<dd/mm/aaaa>` |
| Data(s) das sessões de medição | `<dd/mm/aaaa>` |
| Laboratório / bancada | `<sala, bancada>` |

## 1. Sessão 0: reconhecimento do laboratório

Objetivo: saber o que existe antes de preparar bitstreams e programas. Não mede o core ainda.

### 1.1 Instrumentos disponíveis

Anotar fabricante, modelo e a especificação que importa (está na etiqueta ou no manual).

| Instrumento | Tem? | Modelo | Especificação que importa | Valor | Observação |
|-------------|------|--------|---------------------------|-------|------------|
| Osciloscópio | `<s/n>` | `< >` | Banda (≥ 100 MHz), taxa de amostragem, nº de canais | `< >` | Pontas do próprio laboratório: anotar a atenuação (×1/×10) e se há terra curto (mola) |
| Frequencímetro | `<s/n>` | `< >` | Faixa e resolução | `< >` | Opcional |
| Termômetro / multímetro com termopar | `<s/n>` | `< >` | Resolução (°C) | `< >` | Temperatura ambiente |

O Vivado (Hardware Manager) roda no notebook próprio, com o cabo USB da placa.

### 1.2 Condições ambiente e da placa

| Item | Valor |
|------|-------|
| Data e hora | `< >` |
| Temperatura ambiente (°C) | `< >` |
| Ar-condicionado ligado? | `<s/n>` |
| Alimentação da placa | `<USB / fonte externa>` |
| Placa | Nexys A7-100T, nº de série `< >` |

### 1.3 Verificações rápidas

- [ ] O notebook reconhece a placa no Hardware Manager.
- [ ] O XADC aparece no Hardware Manager (*System Monitor*) e mostra temperatura, VCCINT e VCCAUX.
- [ ] Bitstream atual carregado: `autoteste_perifericos` mostra `End PASS` e LEDs `0xA5A5`.
- [ ] A ponta do osciloscópio alcança os pinos do PMOD com terra curto.
- [ ] Foto da bancada montada.

## 2. Teste 5: condições de cada sessão (repetir em toda sessão)

Ler o XADC pelo Hardware Manager. Antes de ler, deixar a placa ligada alguns minutos para estabilizar.

| Sessão | Data/hora | Momento | Bitstream / frequência | Ligada há (min) | T. ambiente (°C) | T. chip XADC (°C) | VCCINT (V) | VCCAUX (V) | Observação |
|--------|-----------|---------|------------------------|-----------------|------------------|-------------------|------------|------------|------------|
| `< >` | `< >` | antes (core parado/reset) | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| `< >` | `< >` | durante | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| `< >` | `< >` | depois | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |

Referência: o *Report Power* do Vivado estima junção de 25,6 °C com 25 °C de ambiente.

## 3. Teste 1: ILA × simulação (ciclo a ciclo)

### 3.1 Configuração

| Item | Valor |
|------|-------|
| Commit do RTL | `< >` |
| Programa na IMEM | `<autoteste_perifericos / outro>` |
| Clock | 100 MHz |
| Sinais na ILA | PC, instrução registrada, escrita no RF (habilitação, `rd`, dado), endereço/dado/escrita da `data_memory`, desvio tomado |
| Profundidade da ILA (amostras) | `<1024/2048/4096>` |
| Recursos da ILA (LUT/FF/BRAM, do relatório) | `< >` |
| WNS do bitstream de debug | `< >` (comparar com o bitstream sem ILA) |

### 3.2 Capturas

Uma linha por captura. O CSV da ILA e o da simulação ficam em `<pasta>` com o mesmo nome.

| # | Gatilho | Trecho do programa | Amostras | Arquivo CSV (ILA) | Arquivo CSV (xsim) | Ciclos comparados | Divergências | Observação |
|---|---------|--------------------|----------|-------------------|--------------------|-------------------|--------------|------------|
| 1 | Reset liberado / PC = 0 | início | `< >` | `< >` | `< >` | `< >` | `< >` | |
| 2 | PC = `<função>` | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| 3 | Escrita no MMIO (`addr[31:28] = 4`) | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |
| 4 | PC = `_halt` / fim da rodada | `< >` | `< >` | `< >` | `< >` | `< >` | `< >` | |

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

Programa de toggle: frequência do clock = frequência do pino × (2 × nº de instruções do laço).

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
