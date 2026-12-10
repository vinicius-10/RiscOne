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

## Versão do contrato

`1.0.0` = os scripts de 09/12/2026. A extensão decide pela versão quais recursos existem:

- Mudança que acrescenta algo compatível (parâmetro, linha ou arquivo novo, correção de um comportamento
  que o contrato já previa) sobe o **MENOR** e zera a CORREÇÃO.
- Mudança que quebra algo que a extensão usa (tirar ou renomear parâmetro, linha, arquivo ou código de
  saída) sobe o **MAIOR**, e a extensão bloqueia tudo até ser atualizada. Evitar.
- Sem os parâmetros novos, cada script continua igual ao da versão anterior.

Ao mudar o contrato: subir o `contrato` do `processador.json`, acrescentar uma linha no histórico abaixo
e passar o relatório para a sessão da extensão (que atualiza o FLUXO e os parsers de lá).

## Histórico

| Versão | Data | O que mudou |
| :-- | :-- | :-- |
| 1.0.0 | 2026-12-10 | Descritor `processador.json` na raiz; os scripts são os de 09/12/2026 |
| 1.1.0 | 2026-12-10 | Falha do `build_sw` dentro de outro script não aborta mais quem chamou (`NativeCommandError`). `run_tb.ps1`: status `BUILD`, detalhe com o erro do `build_sw` (linhas `error:` do gcc/ligador e a mensagem do `Write-Error`, numa linha) e `log:`, e segue para os próximos testbenches. `trocar_programa.ps1` e `synth.ps1`: imprimem as mesmas linhas de erro com 2 espaços e saem pelo `Write-Error` `build_sw.ps1 <app> falhou (ver <log>)`, código 1, sem abrir o Vivado. `build_sw.txt` passa a ter só o texto das linhas do filho (sem o envelope do erro do PowerShell); continua em UTF-16. Funções comuns em `scripts/comum.ps1` |
| 1.2.0 | 2026-12-10 | Caminhos configuráveis: `pastas` no `processador.json` e as variáveis `RISCV_PROJETO_VIVADO` e `RISCV_PASTA_APPS` (seção acima) nos cinco scripts |
| 1.3.0 | 2026-12-10 | `programar_placa.ps1 -Detect -Rapido`: procura o adaptador USB-JTAG da Digilent nos dispositivos do Windows (CIM, sem Vivado, sem administrador, cerca de 1,5 s), sem escrever em `build/placa/`. Placa = dispositivo composto `USB\VID_0403&PID_6010\<série>` presente, com status OK e descrição do barramento contendo `Digilent` (a Nexys A7 se apresenta como `Digilent USB Device`). Console: `adaptador <id> (<descrição>)` e `placa encontrada (<s> s)`, código 0; ou `SEM_PLACA <motivo>` e `Placa nao encontrada.`, código 3. O adaptador é alimentado pelo USB: com o cabo ligado e a chave POWER em OFF ele continua presente (o `-Rapido` diz "encontrada"; quem confere o FPGA é o `-Detect` sem `-Rapido`). `-Rapido` sem `-Detect` é erro (código 1) |
