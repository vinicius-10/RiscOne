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

Nenhum script lê o descritor ainda.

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
