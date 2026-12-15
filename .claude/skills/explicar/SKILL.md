---
name: explicar
description: Use quando o usuário digitar /explicar ou pedir para explicar algo do projeto — "para que serve X", "o que é X", "o que X faz", "explica X", "não entendi X", "de onde vem X", "como funciona esse trecho", "como você fez X", "qual foi o processo" — sobre um sinal, porta, flag, valor, módulo, bloco always, função, trecho de C/assembly, instrução, conceito do RTL/software deste processador, ou um processo/fluxo (script, teste de laboratório, síntese, varredura, gravação). Separa três modos (valor específico × bloco/trecho de código × processo/fluxo) e define o formato da resposta de cada um. NÃO usar para pedidos de mudança de código, review com achados ou planejamento.
---

# Explicar algo do projeto

Objetivo: o usuário entender **o que a coisa faz** logo na primeira olhada (parágrafo de abertura) e depois **de onde ela vem** e **por que existe**, nessa ordem.

Antes de escrever, leia o código envolvido (declaração, onde é gerado, onde é usado, testbench que cobre). O RTL é a fonte da verdade; não explique de memória. Responda em português.

## Primeiro passo: escolher o modo

| O usuário pergunta sobre... | Modo |
|---|---|
| **Um valor específico**: sinal, fio, flag, porta isolada, campo, constante, parâmetro, valor de enum, registrador, endereço MMIO — "o que é X", "para que serve X", "de onde vem X", "onde X é usado" | **A — Valor** |
| **Um bloco ou parte do programa**: módulo, `always`/`assign` com várias linhas, `case`, função/task, trecho de C ou assembly, rotina (`crt0`, `_halt`), testbench ou um pedaço selecionado no editor — "o que esse trecho faz", "como funciona X", "explica esse bloco" | **B — Bloco** |
| Instrução RV32I ou conceito (ex.: convenção de branch) | Use **B** se a explicação passa pelo hardware que a executa; use **A** se é sobre um campo/valor dela |
| **Um processo ou fluxo**: o que um script faz de ponta a ponta, um teste de laboratório, a sequência síntese → place → route → bitstream, uma varredura, a gravação na placa, "como você fez X", "qual foi o processo", "por que não é só fazer Y" | **C — Processo** |

Se a pergunta misturar os modos (ex.: "o que o `search` faz e o que é `pc_next`"), responda o bloco no modo B e o valor no modo A, nessa ordem, cada um com seu título.

## Abertura (todos os modos): parágrafo da função geral

Toda explicação começa com **um parágrafo curto (1 a 3 frases), direto e técnico**, dizendo a função geral da coisa e, se for o essencial, o mecanismo principal. Sem título antes, sem contexto histórico, sem "vou explicar". Só depois vêm as tabelas de cada modo. **Se o usuário fez uma pergunta direta** ("por que não é só pôr 110 MHz?", "você editou o arquivo?"), a abertura é a resposta a ela, em uma ou duas frases, com o motivo; o resto da explicação vem depois. Exemplos do tom:

> `mem_page0_o` controla quando a RAM é acessada: indica se o endereço do load/store cai nos primeiros 4 KiB, calculado de forma adiantada a partir de `rs1[31:12]` e do sinal do imediato, sem esperar o carry do somador `rs1 + imm`.

> Esse arquivo define os conectores de entrada e saída padrão do projeto: liga cada porta do `top_core` a um pino da Nexys A7 (clock, reset, LEDs, chaves, botões, 7 segmentos, PMOD).

> Porque o MMCM do FPGA não tem um campo "frequência": o hardware dele só multiplica e divide o clock de 100 MHz da placa, e o que se configura são esses números. Para pedir 110 MHz, alguém tem que converter isso em multiplicador e divisores.

## O que você precisa saber antes (todos os modos, quando necessário)

Logo depois da abertura (e da tabela inicial do modo, se houver), inclua uma seção **"O que você precisa saber antes"** sempre que a explicação depender de conceitos que não são do próprio código: clock/período, caminho crítico, STA/WNS/Fmax, etapas do Vivado (síntese, posicionamento, roteamento, bitstream), checkpoint, MMCM, ABI do RISC-V, `$readmemh` etc. **Na dúvida se o usuário sabe, explique.** Cada conceito ganha um subtítulo curto e 2 a 4 tópicos objetivos, com um número concreto (ex.: 100 MHz → 10 ns). Uma tabela é boa quando há etapas ou parâmetros com papel, valores e faixas. Se a coisa tem estrutura interna (ex.: o MMCM), faça um diagrama em texto e explique cada parte do diagrama.

Não repita essa seção para conceitos já explicados na mesma conversa, a menos que o usuário diga que não entendeu.

## Modo A — Valor específico

Foco: **o que o valor significa** e **onde ele é utilizado**.

### A1. Tabela-resumo (logo após o parágrafo de abertura)

Uma tabela direta, sem outro texto entre ela e o parágrafo de abertura: **valor → o que acontece**. Se o efeito depende de outro sinal, inclua as combinações (ex.: `addr_page0_i` × `addr_io_i`) e marque combinações impossíveis como "não acontece" com o motivo curto.

### A2. O que é

Afirmações diretas, sem enquadrar como pergunta. Não escreva "X responde a uma pergunta: ...?". Escreva:

> É um fio de 1 bit que indica se o endereço do load/store está no começo da memória (de `0x000` a `0xFFF`).
>
> - **1** = a RAM pode ser usada.
> - **0** = a RAM fica desligada: o store não escreve e o load não lê dela.

Diga o tipo/largura (fio de 1 bit, barramento de 32 bits, registrador, constante...) e o que cada valor ou estado significa. Se o valor sozinho não basta (ex.: a flag cobre 4 KiB mas a RAM tem 1 KiB), mostre o teste adicional que o consumidor faz.

### A3. Onde é utilizado

Tabela com cada consumidor: **módulo/linha (link `[arquivo.sv:linha](caminho#Lnn)`) → o que faz com o valor**. Se não houver consumidor (valor morto), diga isso — é achado para reportar, não corrigir.

### A4. De onde vem e como é definido

- **Caminho do sinal** entre módulos, em uma linha:
  `execution.mem_page0_o ──► core.data_memory_addr_page0 ──► data_memory.addr_page0_i`
  seguido dos links para declaração e ligações.
- **Como é calculado:** o trecho de código relevante (curto) com o que cada parte faz.
- **Exemplos concretos:** tabela curta de casos reais (instrução, operandos, valor resultante, efeito), incluindo pelo menos um caso de borda. No testbench, aponte onde a referência é calculada se ajudar.

### A5. Por que existe

Seção própria no final: o motivo do projeto (ex.: tirar o carry de 32 bits do caminho crítico até a RAM), o que havia antes e o que mudou. Restrições que decorrem disso (ex.: RAM limitada a 4 KiB, só exato para imediato de 12 bits) vão aqui.

## Modo B — Bloco ou parte do código

Foco: **o que entra, o que sai** e **como a saída é produzida**.

### B1. Tabela de entradas e saídas (logo após o parágrafo de abertura, sempre)

Sem outro texto entre ela e o parágrafo de abertura, monte a tabela de interface do bloco:

| Direção | Nome | Largura/tipo | De onde vem / para onde vai | Significado |
|---|---|---|---|---|
| entrada | `reg_data1_i` | 32 bits | `decoder` (banco de registradores) | valor de rs1 |
| saída | `alu_result_o` | 32 bits | `write_back`, `data_memory` | resultado da operação |

- **Módulo:** as portas reais (agrupe barramentos repetidos, ex.: `io_in0_i..io_in3_i`). Inclua `clk`/`reset` só se o bloco tiver estado.
- **Trecho `always`/`assign`/`case`:** os sinais que ele **lê** (entradas) e os que ele **escreve** (saídas), mesmo que sejam internos ao módulo.
- **Função C/assembly:** argumentos (registrador da ABI: `a0`, `a1`...), retorno, e efeitos colaterais como saídas (memória, MMIO, `sp`). Variáveis globais lidas contam como entradas.
- **Estado interno** (registradores, memória) que o bloco lê e escreve: linha própria com direção "estado".

### B2. Tabela de comportamento

**Entrada/condição → saída/efeito**, só os casos principais (não todas as combinações). Para blocos com clock, separe o que é combinacional do que muda na borda de `clk`.

### B3. Como funciona

Passo a passo curto, na ordem em que o dado flui das entradas da tabela B1 até as saídas. Mostre os trechos de código relevantes com link `[arquivo.sv:linha](caminho#Lnn)` e diga o que cada parte faz. Se o bloco tem submódulos, um diagrama em uma linha ou árvore curta da ligação entre eles.

### B4. Exemplo concreto

Tabela curta com valores reais nas entradas e o que aparece nas saídas (instrução, operandos, resultado), incluindo pelo menos um caso de borda. Aponte o testbench que cobre o bloco, se houver.

### B5. Por que existe / por que é assim

Motivo do projeto para o bloco existir ou estar dividido desse jeito (ex.: comparador de branch separado da ALU por timing), o que havia antes e restrições que decorrem disso.

## Modo C — Processo ou fluxo

Foco: **o que acontece, em que ordem, com quais arquivos**, e **por que foi feito desse jeito e não do jeito óbvio**. Leia o script/Tcl/plano envolvido e, se existirem, os arquivos que ele gerou (`run.tcl`, `resumo.txt`, relatórios em `build/`) para mostrar o que realmente rodou.

### C1. O que você precisa saber antes

A seção acima. No modo C ela quase sempre é necessária.

### C2. Por que é preciso [a parte não óbvia]

Se o usuário perguntou "por que não é só fazer Y", responda numa seção própria, antes do passo a passo, com uma **tabela de opções**: as combinações ou alternativas possíveis, a conta de cada uma e se é válida. Inclua pelo menos **uma opção inválida** com o motivo, para mostrar a restrição. Diga quem faz essa conta ou escolha (ferramenta, script, usuário) e por que o projeto escolheu esse caminho. Para isso, cite a decisão registrada (plano em `docs/planos/`, `DOCUMENTACAO_PROJETO.md`), não um motivo deduzido. Separe o que é exigência do hardware/ferramenta do que é escolha do script.

### C3. O processo completo

Organize em **peças/etapas na ordem em que acontecem**, cada uma com:
- o **comando** que a dispara (bloco `powershell`);
- uma lista numerada do que ela faz, com os comandos Tcl/funções reais e o link `[arquivo:linha](caminho#Lnn)`;
- o **que sai** (arquivos, pastas).

Se uma peça é um arquivo de RTL que "embrulha" outro, mostre a ligação num diagrama em texto. Deixe claro **o que não é feito** quando isso responde à dúvida (ex.: "nenhum arquivo é editado depois de pronto; o checkpoint da base não é salvo de volta"). Feche com **"Por que X funciona"**: o mecanismo que torna o processo válido.

### C4. Por que fazer assim

Uma **tabela comparativa**: o jeito óbvio × o jeito feito, linha a linha (o que muda, o que o teste mede, tempo, limitação). A última linha é a limitação do jeito escolhido.

### C5. Como ler o resultado

Se o processo gerou números, mostre uma **tabela com os dados reais** (das saídas em `build/`, com data). Depois, tópicos dizendo o que cada tendência significa e como isso se liga à bancada ou ao objetivo do teste.

## Regras (todos os modos)

- **Todo nome definido na primeira vez em que aparece:** sigla (VCO, PFD, STA, WNS, DRC, ppm...), parâmetro, termo de ferramenta (checkpoint, netlist, primitiva, IP) ou nome de arquivo com papel especial. Defina na própria frase ou numa tabela de termos. Nunca jogue um nome no texto esperando que o usuário saiba.
- **Nome interno de variável do código** (ex.: `M`, `D`, `O` dentro de uma função do script) só aparece junto com o nome oficial/de hardware que ele representa ("`M` = `MULT_F`"). Prefira sempre o nome oficial no texto.
- **Precisão nas palavras:** não use termos que sugiram outro comportamento (ex.: "previsão" para um cálculo exato, "dentro da RAM" quando a flag cobre 4 KiB). Se o usuário usar um termo impreciso, corrija.
- **Analogias** (ex.: números decimais) só quando o usuário disser que não entendeu ou pedir.
- **Quando o usuário disser que não entendeu ou apontar termo sem explicação:** primeiro reconheça o erro numa frase (de onde veio o nome, sem se justificar). Depois refaça a explicação inteira do começo, com a seção "O que você precisa saber antes" completa, e não só um remendo.
- **Quando o usuário resumir o próprio entendimento:** comece dizendo se está certo ("Isso mesmo" / "Quase isso. Faltam N ajustes:") e corrija em itens numerados, cada um com a frase certa em negrito; feche com a tabela atualizada se algo mudou.
- Se for um conceito sem "de onde vem" (ex.: convenção de branch), a seção de origem vira "Onde aparece no RTL".
- Sem meta-texto ("vou explicar...", "em resumo..."), sem oferecer ajuda no final.
