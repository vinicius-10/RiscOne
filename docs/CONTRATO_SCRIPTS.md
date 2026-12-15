# Scripts e contrato com a extensão do VS Code

Os scripts deste repositório (`software/build_sw.ps1`, `scripts/run_tb.ps1`, `scripts/synth.ps1`,
`scripts/trocar_programa.ps1`, `scripts/programar_placa.ps1`) são chamados também pela extensão do VS Code
do processador (repositório `D:\valuc\tcc\riscv-vscode`). A extensão não tem lógica própria: ela monta a
linha de comando, lê o console e os arquivos de resultado. O contrato completo (parâmetros, linhas do
console com as regex, arquivos, códigos de saída) está no `docs/FLUXO_PROCESSADOR.md` de lá, que a
sessão da extensão mantém. Aqui ficam o descritor e o histórico das versões do contrato.

## Descritor `processador.json`

Arquivo na raiz do repositório que diz quem é o processador para os scripts e a extensão. JSON puro (sem
comentários), UTF-8; quem lê tolera o BOM e ignora os campos que não conhece.

| Campo | Conteúdo |
| :-- | :-- |
| `nome` | Nome do processador (`processador_riscV`) |
| `descricao` | Uma linha para mostrar na extensão |
| `contrato` | Versão do contrato dos scripts, `MAIOR.MENOR.CORREÇÃO` (SemVer, regra abaixo) |
| `top` | Módulo top da síntese (`top_core`) |
| `memorias.imem.arquivo`, `memorias.dmem.arquivo` | Nomes das imagens de memória (`program_bytes.mem`, `data.mem`) |
| `memorias.imem.palavras`, `memorias.dmem.palavras` | Tamanho das memórias em palavras de 32 bits (`1024`, `256`); inteiro > 0. Seção "Tamanho das memórias" abaixo |
| `memorias.dmem.pilhaMinima` | Bytes que dados + `.bss` precisam deixar livres no fim da DMEM para a pilha (`256`); inteiro >= 0 |
| `pastas.projetoVivado` | Projeto do Vivado (`vivado/processador_riscV.xpr`); dele saem as pastas `<nome>.srcs` (RTL, testbenches, XDC, `.mem` instalados) e `<nome>.runs` (`-Run impl_N`) |
| `pastas.apps` | Pasta dos programas (`software/apps`) |

Os caminhos de `pastas` são relativos à raiz (absolutos também valem). Quem lê o descritor são as funções
de `scripts/comum.ps1`, carregadas pelos cinco scripts.

## Caminhos configuráveis

O projeto do Vivado e a pasta dos apps vêm, nesta ordem de prioridade:

1. da variável de ambiente (`RISCV_PROJETO_VIVADO` = caminho do `.xpr`; `RISCV_PASTA_APPS` = pasta dos apps),
   com caminho absoluto ou relativo à raiz;
2. de `pastas.projetoVivado` / `pastas.apps` do `processador.json`;
3. do caminho de sempre (`vivado/processador_riscV.xpr`, `software/apps`).

Se o caminho escolhido não existe, o script para com um `Write-Error` que diz o caminho e de onde ele veio,
por exemplo `Projeto do Vivado nao encontrado: D:\x\y.xpr (de variavel RISCV_PROJETO_VIVADO)` (as origens
são `variavel <nome>`, `processador.json, pastas.<campo>` e `caminho padrao`). O `build_sw.ps1` só precisa
do projeto do Vivado no `-Install`; o `programar_placa.ps1`, só no `-Run`. As saídas continuam nos lugares
de sempre (`build/`, `software/build/<app>/`).

## Tamanho das memórias

O tamanho da IMEM e da DMEM fica escrito só no `processador.json` (`memorias.*.palavras` e
`memorias.dmem.pilhaMinima`); os scripts não têm valor padrão. Quem usa:

- `build_sw.ps1` (menos `-List`): passa os tamanhos em bytes ao `software/common/link.ld`
  (`--defsym=__imem_bytes=<palavras*4>`, `--defsym=__dmem_bytes=<palavras*4>`) e confere se o código cabe na
  IMEM e se dados + `.bss` deixam `pilhaMinima` bytes para a pilha (mensagens de sempre). Não confere o
  RTL: com o descritor diferente do RTL ele compila com o tamanho do descritor.
- `trocar_programa.ps1`: passa as palavras ao `trocar_programa.tcl` (dois `-tclargs` no fim:
  `<palavras_imem> <palavras_dmem>`), que confere se o checkpoint base cobre exatamente esse tamanho. Base de
  outro tamanho falha nessa conferência, antes de gravar qualquer `INIT`: `Vivado falhou (codigo 1). Erros:`
  com o fim do log citando `conferir_cobertura IMEM` (ou `DMEM`), código 2, sem bitstream; a mensagem do Tcl
  (`IMEM: cobertura incompleta (<n> bits sem celula, <n> cobertos)`) fica no `vivado.log`.
- `run_tb.ps1` (menos `-List`) e `synth.ps1` (menos `-Compare` e `-ParseOnly`): antes de tudo (no `synth`,
  antes de apagar a pasta da tag), conferem o RTL com o descritor, lendo o texto: `parameter int
  INSTR_MEM_DEPTH = N` e `parameter int DATA_MEM_DEPTH = N` do `core.sv` (padrões usados pelo `top_core`) e
  as `localparam int` de mesmo nome do `tb_core.sv`. O `core.sv` e o `tb_core.sv` continuam com os números;
  mudar o tamanho = mudar os três arquivos (o `top_core`, o `tb_program`, o `tb_autoteste` e o
  `tb_netlist_program` usam os padrões do `core`). Limites que a conferência não vê: a DMEM vai até 4 KiB
  (1024 palavras; acima disso a `data_memory` tem um `$error` de elaboração), e os testes de fronteira do
  `tb_core` em `0x400` supõem DMEM de 1 KiB, então outro tamanho de DMEM também exige ajustar esses testes.
- `programar_placa.ps1` não usa.

Erros (`Write-Error`, código 1, nada escrito em `build/` além do registro de execução):

```text
Get-Memorias : processador.json nao encontrado: <caminho> (tamanho das memorias em memorias.imem.palavras, memorias.dmem.palavras e memorias.dmem.pilhaMinima)
Get-Memorias : processador.json sem o campo memorias.dmem.palavras: <caminho>
Get-Memorias : processador.json com valor invalido em memorias.imem.palavras (<valor em JSON, ex. "1024" ou 1.5>; precisa ser inteiro >= 1): <caminho>
Assert-MemoriasRtl : Tamanho das memorias no RTL diferente do processador.json (imem 1024, dmem 512 palavras): DATA_MEM_DEPTH = 256 em core.sv, DATA_MEM_DEPTH = 256 em tb_core.sv
Assert-MemoriasRtl : INSTR_MEM_DEPTH nao encontrado (ou repetido) em <caminho do .sv>
```

É o erro de sempre do PowerShell: a mensagem pode vir quebrada em mais de uma linha (120 colunas com a saída
redirecionada), seguida de `No <script>:<linha> caractere:<n>`, das linhas `+ ...` e de `CategoryInfo` /
`FullyQualifiedErrorId`. No `synth.ps1` o código 1 também quer dizer "timing viola": sem resumo no console, é
erro.

**Linha no `resumo.txt` do `synth.ps1`.** Última linha do arquivo (só do arquivo; o console não a mostra):

```text
memorias imem=1024 dmem=256
```

Regex `^memorias imem=(\d+) dmem=(\d+)$`, em palavras. Vem do `vivado.log` da base (o `MEM_DEPTH` com que a
síntese montou a `instruction_memory` e a `data_memory`), então descreve a base mesmo que o descritor mude
depois; o `-ParseOnly` também a escreve (refazer o resumo de uma base antiga acrescenta a linha). Sem esses
parâmetros no log a linha não é escrita: base de tamanho desconhecido.

## Versão do contrato

`1.0.0` = os scripts de 09/12/2026. A extensão decide pela versão quais recursos existem:

- Mudança que acrescenta algo compatível (parâmetro, linha ou arquivo novo, correção de um comportamento
  que o contrato já previa) sobe o **MENOR** e zera a CORREÇÃO.
- Mudança que quebra algo que a extensão usa (tirar ou renomear parâmetro, linha, arquivo ou código de
  saída) sobe o **MAIOR**, e a extensão bloqueia tudo até ser atualizada. Evitar.
- Sem os parâmetros novos, cada script continua igual ao da versão anterior.

Ao mudar o contrato: subir o `contrato` do `processador.json`, acrescentar uma linha no histórico abaixo
e passar o relatório para a sessão da extensão (que atualiza o FLUXO e os parsers de lá).

## Registro de execução (`build/execucoes/`)

Cada script (`build_sw`, `run_tb`, `synth`, `trocar_programa`, `programar_placa`) cria
`build/execucoes/<script>-<pid>.json` ao começar e grava `fim` e `codigo` no mesmo arquivo ao terminar
(bloco `finally`, que roda também num erro e no Ctrl+C: aí o `codigo` é 1). Processo morto (`taskkill`)
deixa o arquivo sem `fim`. A extensão do VS Code observa a pasta para mostrar os jobs, inclusive os
rodados no terminal.

```json
{
    "script":  "programar_placa",
    "args":  [ "-Detect" ],
    "pid":  11904,
    "inicio":  "2026-12-10T09:17:21-03:00",
    "log":  "D:\\valuc\\tcc\\processador_riscV\\build\\placa\\vivado.log",
    "fim":  "2026-12-10T09:17:36-03:00",
    "codigo":  3
}
```

| Campo | Conteúdo |
| :-- | :-- |
| `script` | Nome do script sem `.ps1` (o mesmo do nome do arquivo) |
| `args` | Parâmetros recebidos, na forma `-Nome valor` (os posicionais também: `run_tb.ps1 tb_alu` vira `["-Testbench", "tb_alu"]`); switch = só `-Nome` |
| `pid` | `$PID` do `powershell.exe` que roda o script (num `.\scripts\x.ps1` no terminal, o do terminal) |
| `inicio`, `fim` | ISO 8601 com fuso, sem fração de segundo |
| `log` | `vivado.log` que o script vai escrever (`synth`: `build/synth/<tag>/`, `null` no `-ParseOnly`; `trocar_programa`: `build/programa/<app>/`; `programar_placa`: `build/placa/`), ou `null` (`run_tb`, `build_sw`) |
| `codigo` | Código de saída do script |

- UTF-8 sem BOM, escrito pelo `ConvertTo-Json` do PowerShell 5.1 (recuo irregular, JSON válido). O
  arquivo é reescrito inteiro no fim; quem lê deve tolerar um arquivo vazio ou incompleto no instante
  em que ele é escrito (ler de novo no próximo evento).
- Sem registro: o `build_sw` chamado por outro script (a variável `RISCV_EXECUCAO_ANINHADA` existe só
  durante essa chamada) e as consultas rápidas `run_tb.ps1 -List`, `build_sw.ps1 -List`,
  `synth.ps1 -Compare` e `programar_placa.ps1 -Detect -Rapido`.
- Ficam os 20 registros mais recentes (por data de escrita): ao criar um, os mais velhos são apagados,
  menos os de processos vivos.
- O registro não muda o console nem o código de saída; se não der para escrever, o script segue sem ele.

## Histórico

| Versão | Data | O que mudou |
| :-- | :-- | :-- |
| 1.0.0 | 2026-12-10 | Descritor `processador.json` na raiz; os scripts são os de 09/12/2026 |
| 1.1.0 | 2026-12-10 | Falha do `build_sw` dentro de outro script não aborta mais quem chamou (`NativeCommandError`). `run_tb.ps1`: status `BUILD`, detalhe com o erro do `build_sw` (linhas `error:` do gcc/ligador e a mensagem do `Write-Error`, numa linha) e `log:`, e segue para os próximos testbenches. `trocar_programa.ps1` e `synth.ps1`: imprimem as mesmas linhas de erro com 2 espaços e saem pelo `Write-Error` `build_sw.ps1 <app> falhou (ver <log>)`, código 1, sem abrir o Vivado. `build_sw.txt` passa a ter só o texto das linhas do filho (sem o envelope do erro do PowerShell); continua em UTF-16. Funções comuns em `scripts/comum.ps1` |
| 1.2.0 | 2026-12-10 | Caminhos configuráveis: `pastas` no `processador.json` e as variáveis `RISCV_PROJETO_VIVADO` e `RISCV_PASTA_APPS` (seção acima) nos cinco scripts |
| 1.3.0 | 2026-12-10 | `programar_placa.ps1 -Detect -Rapido`: procura o adaptador USB-JTAG da Digilent nos dispositivos do Windows (CIM, sem Vivado, sem administrador, cerca de 1,5 s), sem escrever em `build/placa/`. Placa = dispositivo composto `USB\VID_0403&PID_6010\<série>` presente, com status OK e descrição do barramento contendo `Digilent` (a Nexys A7 se apresenta como `Digilent USB Device`). Console: `adaptador <id> (<descrição>)` e `placa encontrada (<s> s)`, código 0; ou `SEM_PLACA <motivo>` e `Placa nao encontrada.`, código 3. O adaptador é alimentado pelo USB: com o cabo ligado e a chave POWER em OFF ele continua presente (o `-Rapido` diz "encontrada"; quem confere o FPGA é o `-Detect` sem `-Rapido`). `-Rapido` sem `-Detect` é erro (código 1) |
| 1.4.0 | 2026-12-10 | Registro de execução em `build/execucoes/<script>-<pid>.json` (seção acima) |
| 1.5.0 | 2026-12-10 | `synth.ps1 -Bitstream`: `write_bitstream` depois do route e dos relatórios → `build/synth/<tag>/top_core.bit`, com o programa do `-App` e mesmo com o timing violado (código 1 continua "timing viola, run ok"); implica `-SaveDcp`. Console: etapa `Vivado (sintese + place + route + bitstream) em ...`, linha `Bitstream: <caminho> (write_bitstream <s> s)` no resumo (e no `resumo.txt`) e `bitstream: <caminho>` depois do resumo. Falha do `write_bitstream` = código 2. Com `-SynthOnly` é erro (código 1). O `-ParseOnly` reconhece pelo `run.tcl` que o run teve bitstream |
| 1.6.0 | 2026-12-10 | `programar_placa.ps1 -Base <tag>`: grava `build/synth/<tag>/top_core.bit` (o do `synth.ps1 -Bitstream`); exatamente um de `<app>` / `-Run` / `-Bit` / `-Base`, ou `-Detect`. `.bit` inexistente: `Bitstream nao encontrado: <caminho> (rode synth.ps1 -Tag <tag> -Bitstream)`, código 1 |
| 1.7.0 | 2026-12-10 | `programar_placa.ps1` (gravar e `-Detect`) com o cabo ligado e a placa desligada (chave POWER em OFF): antes saía com código 2 ("Vivado falhou", `open_hw_target` sem dispositivos na cadeia JTAG); agora `SEM_PLACA nenhum dispositivo na cadeia JTAG de <alvo> (placa desligada? confira a chave POWER)` e `Placa nao encontrada.`, código 3 |
| 1.8.0 | 2026-12-10 | Tamanho das memórias só no `processador.json` (seção "Tamanho das memórias"): campos `memorias.imem.palavras`, `memorias.dmem.palavras` e `memorias.dmem.pilhaMinima`, passados ao `link.ld` (`--defsym`) e ao `trocar_programa.tcl` (dois `-tclargs` a mais). Sem o arquivo ou sem um campo, `build_sw.ps1`, `trocar_programa.ps1`, `run_tb.ps1` e `synth.ps1` param com erro, código 1 (antes funcionavam sem o `processador.json`). `run_tb.ps1` e `synth.ps1` conferem `core.sv` e `tb_core.sv` com o descritor e param se não bater. Última linha do `resumo.txt` (só do arquivo): `memorias imem=<palavras> dmem=<palavras>`. Console sem mudança nos casos que já funcionavam |
| 1.8.1 | 2026-12-15 | `trocar_programa.ps1 -Run <impl_N>`: o checkpoint da run é achado pelo sufixo, `*_postroute_physopt.dcp` antes de `*_routed.dcp`, e não mais pelos nomes `top_core_*`. Assim uma run com outro top (ex.: `top_core_ila`, com a ILA) funciona. Console e arquivos de saída sem mudança (o bitstream continua `build/programa/<app>/top_core.bit`) |
| 1.9.0 | 2026-12-15 | `programar_placa.ps1` (gravação): se existir um `.ltx` de mesmo nome ao lado do `.bit` (o Vivado grava os dois, ex.: `top_core_ila.bit` + `top_core_ila.ltx`), ele vai para `PROBES.FILE` e `FULL_PROBES.FILE` antes de gravar, e depois o Vivado atualiza as sondas. Console: linha `sondas: <caminho do .ltx>` depois de `bitstream:`, e `PLACA: sondas <caminho>` no log. Sem `.ltx`, nada muda (`PROBES.FILE` vazio, como antes). Vale para qualquer debug core, não só a ILA |
| 1.10.0 | 2026-12-15 | Preparo da gravação em paralelo: `programar_placa.ps1 -Preparar` abre o Hardware Manager e a placa (sem bitstream), escreve `build/placa/preparo/pronto.txt` (console: `placa preparada: aguardando o bitstream`) e espera o pedido. `programar_placa.ps1 -Preparado -Bit|-App|-Run|-Base` escreve o pedido `gravar.txt` (linha 1: o `.bit`; linha 2: o `.ltx`, se houver) e sai com 0, ou com 1 se não há preparo esperando (`Nenhum preparo esperando a gravacao`). O preparo grava e sai com os mesmos códigos e linhas (`PLACA: …`, `placa gravada`). Sem os switches, nada muda. `-Preparar` não leva bitstream |
| 1.11.0 | 2026-12-15 | Preparo do checkpoint em paralelo: `trocar_programa.ps1 -Preparar -Base <tag>` (ou `-Run <impl_N>`) abre o checkpoint num Vivado próprio, em `build/troca_preparo/` (console: `base preparada: aguardando o programa`; `base.txt` guarda a base), e espera. `trocar_programa.ps1 <App> -Base|-Run <nome> -Preparado` confere que o preparo é da mesma base, faz as conferências de sempre e escreve `pedido.txt`; sai com 0, ou com 1 se não há preparo esperando (`Nenhum preparo esperando o programa`) ou se é de outra base. O preparo gera o `.bit` em `build/programa/<App>/` e sai com as mesmas linhas e códigos do trocar (`TROCA: …`, `bitstream: …`). Sem os switches, nada muda. `-Preparar` não leva `<App>`, `-CheckOnly`, `-Sim` nem `-Preparado` |
