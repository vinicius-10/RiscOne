# Análise de testes em laboratório

> Criado em 2026-12-07. Levantamento das opções de teste em bancada (osciloscópio, ILA, etc.) para
> decidir quais entram no TCC. Preencher a coluna **Decisão** e depois detalhar só os escolhidos.

## Critério

Um teste só agrega se fortalecer um dos dois eixos do trabalho:

1. **Projeto e validação do core**: o que foi verificado em simulação é o que roda na placa.
2. **Otimização de timing**: a análise estática (STA) e a frequência alcançada se confirmam no chip real.

Preferir **2 a 3 experimentos bem feitos** a vários superficiais.

## Tabela de decisão

| # | Teste | Instrumentos | O que demonstra | Eixo | Valor | Esforço | O que precisa | Decisão |
|---|-------|--------------|-----------------|------|-------|---------|---------------|---------|
| 1 | **ILA × simulação (ciclo a ciclo)** | ILA (Hardware Manager), xsim | O hardware se comporta exatamente como a simulação: mesmo PC, instrução e escrita em cada ciclo | Validação | Alto | Médio | Bitstream de debug (*Set Up Debug* pós-síntese, sem mudar RTL); script para comparar CSV da ILA com o xsim | ☐ |
| 2 | **Margem de frequência (overclock) com osciloscópio + ILA + STA** | Osciloscópio ou frequencímetro, ILA, `synth.ps1`/`familias.tcl` | Fmax do STA × frequência em que o chip falha de fato; se a primeira falha ocorre no caminho que o STA apontou como crítico | Timing | Alto | Alto | Bitstreams à parte com Clocking Wizard (MMCM) em frequências crescentes; programa de toggle; `autoteste_perifericos` no modo contínuo (BTNU), que conta rodadas/erros e guarda o primeiro grupo que falhou (grupos 12–15 = famílias do caminho crítico) | ☐ |
| 3 | CPI = 1 e tempo de execução (osciloscópio) — **vira etapa do teste 2** | Osciloscópio (≥ 100 MHz, ponta com terra curto) | Na prática só mede a frequência do clock: num monociclo o CPI = 1 vale por construção (ver nota abaixo) | — | Baixo | Baixo | Programa de toggle usando o PMOD (`io_out2`), reaproveitado no teste 2 | ☐ (etapa do 2) |
| 4 | Consumo de energia | Fonte de bancada / amperímetro, medidor USB | Corrente com FPGA não configurada, core em reset e core rodando; comparação com o *Power Report* do Vivado | — | Baixo | Baixo | Alimentação pela entrada externa da placa | ☒ Descartado (ver nota) |
| 5 | Temperatura e tensões (XADC) | Hardware Manager (XADC); câmera térmica opcional | Temperatura do chip parado × rodando; VCCINT/VCCAUX | — | Baixo | Muito baixo | Nada no RTL (leitura pelo Hardware Manager) | ☑ Vai ter, como registro das condições (ver nota) |
| 6 | Margem × temperatura | Soprador/câmara térmica + teste 2 | A frequência de falha cai com a temperatura; por que o STA usa o *corner* lento | Timing | Médio | Alto | Depende do teste 2 já montado | ☒ Descartado: sem estufa/câmara térmica no laboratório; soprador arrisca a placa (BGA, conectores) |
| 7 | Latência entrada → saída e bounce do botão | Osciloscópio 2 canais, gerador de funções | Jitter do *polling* sem interrupções; repique do botão | — | Baixo | Baixo | Programa de *polling* | ☒ Descartado: mede a placa, não o processador; latência previsível pelo código |
| 8 | Consumo por instrução (side-channel) | Resistor shunt + osciloscópio sensível | Laços de `add`, `lw`/`sw` e desvios consomem diferente | — | Baixo | Alto | Acesso à alimentação; sinal pequeno e ruidoso na Nexys A7 | ☒ Descartado (fica como trabalho futuro): sinal pequeno e ruidoso na Nexys A7 |
| 9 | Frequencímetro no toggle | Frequencímetro | Precisão do oscilador de 100 MHz (ppm); separa o erro do clock do erro da medição | Validação | Baixo | Muito baixo | Mesmo programa do teste 3 (entra como verificação dentro do 3 ou do 2) | ☒ Descartado: o osciloscópio basta para conferir a frequência do MMCM no teste 2 |

**Valor**: quanto o resultado acrescenta ao texto/defesa. **Esforço**: tempo de preparo e de laboratório.

### Nota sobre o teste 3 (rebaixado em 2026-12-07)

Num monociclo o CPI = 1 é garantido pela construção: o core não tem *stall*, espera de memória nem
pipeline, e a cada borda de clock o PC avança e a instrução termina. Isso já está no RTL e nas simulações
(`tb_core`, `tb_program`), então medir no osciloscópio não prova nada que pudesse dar diferente. O período
do toggle só depende da **frequência do clock**. Por isso o teste 3 deixa de ser um experimento à parte:
o programa de toggle vira a ferramenta do teste 2 para confirmar a frequência gerada pelo MMCM. Uma figura
do osciloscópio pode ilustrar a placa funcionando, mas sem apresentá-la como "validação do CPI".

O que importa num monociclo é o **período do clock** (o ciclo precisa caber a instrução mais lenta inteira),
e é isso que o teste 2 põe à prova no hardware.

### Nota sobre o teste 4 (descartado em 2026-12-07)

O *Report Power* pós-implementação do Vivado deu **0,141 W** no total: 0,097 W estática (69%, fuga do
XC7A100T inteiro, que depende do dispositivo e não do projeto) e **0,044 W dinâmica** (sinais 23 mW, lógica
14 mW, I/O 4 mW, clocks 2 mW). Condições: processo típico, 25 °C, atividade *vectorless* (confiança
**Low**). Está dentro do esperado para um core pequeno.

Medir na bancada não compensa: os ~44 mW dinâmicos viram uns 10 mA na entrada de 5 V, escondidos nas
centenas de mA da placa; a fonte de bancada tem resolução de ~10 mA; e a comparação seria com uma
estimativa de confiança baixa. Nos trabalhos comparáveis de `docs/REFERENCIAS_ARTIGOS.md`, os que falam de
potência usam estimativa da ferramenta (#28, #30, #31) ou modelo teórico (#11); nenhum mede em bancada.
No TCC basta citar o relatório com essas condições. Opcional: SAIF de uma simulação para subir a confiança.

### Nota sobre o teste 5 (confirmado em 2026-12-07)

Não é um experimento à parte, e sim o **registro das condições** de cada sessão de laboratório, para que
os resultados (principalmente a frequência de falha do teste 2) possam ser comparados entre si e com o
*Report Power*, que supõe 25 °C de ambiente. Custa pouco e evita a pergunta "em que condições foi medido?".

Registrar, em cada sessão:

- **Temperatura ambiente do laboratório** (termômetro ou multímetro com termopar), no início e no fim.
- **Temperatura do chip pelo XADC** (Hardware Manager → *System Monitor*, sem mudar o RTL): antes dos
  testes (placa recém-configurada, core parado ou em reset), durante e depois dos testes.
- **VCCINT e VCCAUX pelo XADC** nos mesmos momentos.
- Tempo que a placa ficou ligada antes de cada leitura (o chip leva alguns minutos para estabilizar).
- **Câmera térmica: opcional**, se houver no laboratório. Dá uma figura do chip e da placa, mas o XADC já
  mede a temperatura da junção, que é o dado que importa.

Anotar tudo numa tabela única (sessão, horário, ambiente, chip, VCCINT, VCCAUX, frequência/bitstream em
teste). Comparar a temperatura do chip com a junção estimada pelo Vivado (25,6 °C a 25 °C de ambiente).

## Recomendação

1. **Teste 1 (ILA × xsim)**: principal experimento de validação em hardware.
2. **Teste 2 (overclock com os três instrumentos)**: o mais original; liga a placa ao capítulo de timing.
   Usa o programa de toggle (antigo teste 3) para medir a frequência real do MMCM.

Os demais só se sobrar tempo ou como menção em trabalhos futuros.

## Osciloscópio + ILA juntos: quando vale

- **Para medir tempo de execução, quase não agrega.** A ILA roda no mesmo clock do core e já conta os
  ciclos exatamente; o osciloscópio só confirmaria que N ciclos × 10 ns batem, ou seja, que o clock
  é 100 MHz. Isso cabe numa linha de tabela como verificação cruzada.
- **No teste 2 a combinação agrega de verdade**, cada instrumento com um papel:
  1. osciloscópio/frequencímetro: confirma a frequência real gerada pelo MMCM;
  2. ILA: mostra qual instrução e qual sinal divergem primeiro da simulação quando o
     `autoteste_perifericos` começa a falhar;
  3. STA: indica a família de caminhos com o pior slack.

  A pergunta do experimento: **a primeira falha no silício está no caminho que o STA apontou?** Se sim,
  a análise está validada; se não, discutir variação do chip, temperatura e margem do *corner*.

## Cuidados

- Os bitstreams de debug (ILA) e de overclock (MMCM) ficam **à parte** do projeto principal: o core
  continua sem MMCM e as medições de área/Fmax em `docs/TIMING.md` usam o bitstream sem ILA.
- A ILA ocupa BRAM/LUTs e os sinais com `mark_debug` não são otimizados, o que muda o roteamento. No
  teste 2, medir a frequência de falha **sem ILA** e usar a versão **com ILA** só para localizar a falha.
- A profundidade de captura da ILA é limitada (ex.: 1024–4096 amostras = 10–40 µs a 100 MHz): basta para
  um trecho do programa, não para ele inteiro. Escolher bem o gatilho (PC de uma função, escrita no
  MMIO, chegada em `_halt`).
- Sinais candidatos para a ILA: PC e instrução registrada (`search`), endereço/dado de escrita do
  banco de registradores, endereço/dado da `data_memory`, desvio tomado.
- Osciloscópio: banda ≥ 100 MHz e ponta com terra curto (mola) para não distorcer o sinal do PMOD.

## Decisões

Decidido em 2026-12-07 (a confirmar com o orientador na quarta, 09/12/2026):

- **Seguem:** teste 5 (condições em toda sessão), teste 1 (ILA × simulação) e teste 2 (overclock com
  osciloscópio + ILA + STA; o antigo teste 3 vira a etapa de medir a frequência).
- **Descartados:** 4, 6, 7, 8 e 9 (motivos na tabela).
- **Sequência:** sessão 0 de reconhecimento (instrumentos e condições ambiente) → preparar bitstreams e
  programas → teste 5 em toda sessão → teste 1 → teste 2a (varredura sem ILA) → teste 2b (falha com ILA).
- Coleta em [DADOS_LABORATORIO.md](DADOS_LABORATORIO.md); etapa "Testes em laboratório" no roadmap.
