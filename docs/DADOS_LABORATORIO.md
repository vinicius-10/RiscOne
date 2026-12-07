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

## 5. Arquivos e fotos

| Arquivo | Conteúdo | Sessão |
|---------|----------|--------|
| `< >` | `< >` | `< >` |
