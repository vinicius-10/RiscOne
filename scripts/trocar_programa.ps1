<#
.SYNOPSIS
    Troca o programa de um checkpoint ja roteado (prototipo A): grava o INIT das LUTRAMs da IMEM e
    da DMEM e dos FFs da instrucao registrada e gera o .bit, sem sintese nem implementacao.

.EXAMPLE
    .\scripts\synth.ps1 -Tag base -App selftest -SaveDcp          # uma vez: checkpoint roteado
    .\scripts\trocar_programa.ps1 autoteste_placa -Base base      # -> build/programa/autoteste_placa/top_core.bit
    .\scripts\trocar_programa.ps1 autoteste_placa -Base base -Sim # tambem roda o programa no netlist funcsim
    .\scripts\trocar_programa.ps1 leds -Base base -CheckOnly      # so confere a cobertura (sem .bit)
    .\scripts\trocar_programa.ps1 calculadora -Run impl_3         # base = implementacao impl_3 do projeto (GUI)
    .\scripts\trocar_programa.ps1 -Preparar -Base base            # abre o checkpoint e espera o programa (job longo)
    .\scripts\trocar_programa.ps1 autoteste_placa -Base base -Preparado   # manda o programa ao -Preparar

.NOTES
    Base: -Base <tag> usa o checkpoint do synth.ps1 -SaveDcp e os .mem ao lado dele. -Run <impl_N>
    usa a implementacao escolhida no Vivado (<projeto>.runs/<Run>/, so leitura; o projeto vem de
    $env:RISCV_PROJETO_VIVADO, do processador.json ou e o vivado/processador_riscV.xpr):
    <top>_postroute_physopt.dcp se existir (phys_opt depois do route), senao <top>_routed.dcp (o top pode ser
    top_core ou top_core_ila, com a ILA);
    o programa dela sao os .mem instalados em sources_1/imports/new (os da implementacao: se forem
    trocados depois, a conferencia da base falha e nada e gerado).
    Usa scripts/trocar_programa.tcl. Saida em build/programa/<App>/ (ignorado pelo git):
      top_core.bit, top_core_trocado.dcp, trocar.log, vivado.log e, com -Sim, top_core_funcsim.v e
      os logs do xsim (tb_netlist_program sem reset, partindo do estado da configuracao).
    O checkpoint base precisa ter a IMEM como LUTRAM (P1b, porta de escrita): numa ROM em LUTs o
    programa esta espalhado na logica e nao ha o que trocar.
    Tamanho das memorias (palavras) so do processador.json (memorias.imem.palavras e
    memorias.dmem.palavras; sem eles o script para com erro): base de outro tamanho falha na
    conferencia da cobertura e nada e gerado.
    Preparo (contrato 1.11.0): -Preparar abre o checkpoint em build/troca_preparo/ (Vivado proprio, sem
    o programa), escreve pronto.txt e espera pedido.txt. -Preparado (depois da compilacao) confere que o
    preparo e da mesma base (base.txt), faz as conferencias e escreve pedido.txt; o preparo gera o .bit
    na pasta do programa e sai. Sem preparo esperando, -Preparado sai com 1.
    Codigo de saida: 0 se tudo deu certo, 1 se a simulacao falhou (ou -Preparado sem preparo), 2 se o Vivado falhou.
#>
param(
    [Parameter(Position = 0)]
    [string]$App,                 # software/apps/<App> (compilado com build_sw.ps1) ou 'placa' (.mem instalados); sem -Preparar
    [string]$Base,                # tag do synth.ps1 -SaveDcp (build/synth/<Base>/top_core_routed.dcp)
    [string]$Run,                 # ou: run de implementacao do projeto (ex.: impl_3), em vez de -Base
    [switch]$CheckOnly,           # so confere cobertura e leitura de volta, sem write_bitstream
    [switch]$Sim,                 # gera o netlist funcsim e roda o tb_netlist_program nele
    [switch]$Preparar,            # abre o checkpoint da base antes do programa existir e espera o -Preparado
    [switch]$Preparado,           # manda o programa de <App> ao preparo (-Preparar) da mesma base
    [int]$TimeoutMin = 30,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root    = Split-Path -Parent $PSScriptRoot
$Srcs    = Get-PastaSrcs   # <projeto do Vivado>.srcs (docs/CONTRATO_SCRIPTS.md)
$MemDir  = Join-Path $Srcs 'sources_1\imports\new'
$PrepDir = Join-Path $Root 'build\troca_preparo'   # preparo: pronto.txt, pedido.txt, base.txt (fora de build/programa)
$Tcl     = Join-Path $PSScriptRoot 'trocar_programa.tcl'

if ($Preparar -and ($App -or $CheckOnly -or $Sim -or $Preparado)) {
    Write-Error '-Preparar nao leva <App>, -CheckOnly, -Sim nem -Preparado'
}
if (-not $Preparar -and -not $App) { Write-Error 'Informe o programa: <App> (ou -Preparar)' }
$Out = if ($App) { Join-Path $Root "build\programa\$App" } else { $PrepDir }

Start-Registro 'trocar_programa' $PSBoundParameters (Join-Path $Out 'vivado.log')
try {   # ate o fim do script; o finally fecha o registro de execucao (build/execucoes)

$Mem = Get-Memorias   # tamanho das memorias do processador.json (vai para o .tcl)
if ([bool]$Base -eq [bool]$Run) { Write-Error 'Informe a base: -Base <tag do synth.ps1> ou -Run <impl_N do projeto> (so um)' }
if ($Base) {
    $Dcp     = Join-Path $Root "build\synth\$Base\top_core_routed.dcp"
    $BaseMem = Split-Path -Parent $Dcp
    if (-not (Test-Path $Dcp)) { Write-Error "Checkpoint base nao encontrado: $Dcp (rode synth.ps1 -Tag $Base -SaveDcp)" }
} else {
    $RunDir  = Join-Path (Get-PastaRuns) $Run
    # O top pode ter outro nome (ex.: top_core_ila, com a ILA): acha pelo sufixo, o pos-phys_opt antes do routed.
    $Dcp     = @('*_postroute_physopt.dcp', '*_routed.dcp') | ForEach-Object {
                   Get-ChildItem -Path $RunDir -Filter $_ -File -ErrorAction SilentlyContinue | Sort-Object Name
               } | Select-Object -First 1 -ExpandProperty FullName
    $BaseMem = $MemDir
    if (-not $Dcp) { Write-Error "Checkpoint roteado nao encontrado em $RunDir (rode a implementacao do $Run no Vivado)" }
}
Write-Host "base: $Dcp"
$fwd = { param($x) $x -replace '\\', '/' }

if ($Preparado) {
    # O preparo tem que ser desta base: o -Preparar gravou a base em base.txt.
    if (-not (Test-Path (Join-Path $PrepDir 'pronto.txt'))) { Write-Error 'Nenhum preparo esperando o programa: rode trocar_programa.ps1 -Preparar antes' }
    $baseDoPreparo = Get-Content (Join-Path $PrepDir 'base.txt') -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($baseDoPreparo -ne $Dcp) { Write-Error "O preparo esperando e de outra base ($baseDoPreparo), nao de $Dcp" }
}

if ($Preparar) {
    # Abre o checkpoint e espera o programa. O .bit sai na pasta do programa, indicada no pedido.
    New-Item -ItemType Directory -Force $PrepDir | Out-Null
    Get-ChildItem $PrepDir -Force | Remove-Item -Recurse -Force
    Set-Content -Path (Join-Path $PrepDir 'base.txt') -Value $Dcp -Encoding ascii
    $quoted = @('-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', (& $fwd $Tcl),
                '-tclargs', 'preparar', (& $fwd $Dcp), (& $fwd $PrepDir), (& $fwd $BaseMem), $Mem.ImemPalavras, $Mem.DmemPalavras) |
        ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') -ArgumentList $quoted `
        -WorkingDirectory $PrepDir -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $PrepDir 'stdout.txt') -RedirectStandardError (Join-Path $PrepDir 'stderr.txt')
    $null = $p.Handle  # sem isso o PowerShell 5.1 perde o ExitCode
    $limite = (Get-Date).AddMinutes($TimeoutMin); $avisou = $false
    while (-not $p.WaitForExit(500)) {
        if (-not $avisou -and (Test-Path (Join-Path $PrepDir 'pronto.txt'))) {
            Write-Host 'base preparada: aguardando o programa'; $avisou = $true
        }
        if ((Get-Date) -gt $limite) {
            try { $p.Kill() } catch {}
            Write-Host "TIMEOUT apos $TimeoutMin min" -ForegroundColor Red; Exit-Script 2
        }
    }
    $log = Get-Content (Join-Path $PrepDir 'vivado.log') -ErrorAction SilentlyContinue
    $log | Where-Object { $_ -match '^TROCA:' } | ForEach-Object { Write-Host ($_ -replace '^TROCA:\s*', '') }
    if ($p.ExitCode -ne 0 -or -not ($log -match '^TROCA: OK')) {
        Write-Host "Vivado falhou (codigo $($p.ExitCode)). Erros:" -ForegroundColor Red
        $log | Where-Object { $_ -match '^ERROR|^CRITICAL' } | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
        $log | Select-Object -Last 8 | ForEach-Object { Write-Host "  | $_" }
        Write-Host "  log: $(Join-Path $PrepDir 'vivado.log')"
        Exit-Script 2
    }
    Write-Host ("Vivado (preparo, do inicio ao fim): {0:N1} s" -f $sw.Elapsed.TotalSeconds)
    $saida = $log | Where-Object { $_ -match '^TROCA: saida (.*) (bit|check)$' } | Select-Object -First 1
    if ($saida -match '^TROCA: saida (.*) bit$') { Write-Host "bitstream: $(Join-Path $Matches[1] 'top_core.bit')" }
    Exit-Script 0
}

New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Force | Remove-Item -Recurse -Force
if ($App -eq 'placa') {
    Copy-Item (Join-Path $MemDir '*.mem') $Out
} else {
    $swLog = Join-Path $Out 'build_sw.txt'
    if ((Invoke-BuildSw $App $swLog) -ne 0) {
        Get-BuildSwErro $swLog | ForEach-Object { Write-Host "  $_" }
        Write-Error "build_sw.ps1 $App falhou (ver $swLog)"
    }
    Copy-Item (Join-Path $Root "software\build\$App\*.mem") $Out
}

$modo = if ($CheckOnly) { 'check' } else { 'bit' }
if ($Preparado) {
    # Pedido ao preparo: os .mem ja estao na pasta do programa; o preparo grava o .bit ali.
    $pedido = Join-Path $PrepDir 'pedido.tmp'
    $linhas = @((& $fwd (Join-Path $Out 'program_bytes.mem')), (& $fwd (Join-Path $Out 'data.mem')), $modo,
                $(if ($Sim) { 'sim' } else { 'nosim' }), (& $fwd $Out))
    Set-Content -Path $pedido -Value $linhas -Encoding ascii
    Move-Item -Force $pedido (Join-Path $PrepDir 'pedido.txt')
    Write-Host "programa $App pedido ao preparo"
    Exit-Script 0
}

# Executa uma ferramenta do Vivado com saida em arquivo; devolve o codigo de saida.
function Invoke-Tool([string]$tool, [string[]]$toolArgs, [string]$logName) {
    $quoted = $toolArgs | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }
    $p = Start-Process -FilePath (Join-Path $VivadoBin "$tool.bat") -ArgumentList $quoted `
        -WorkingDirectory $Out -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $Out "$logName.txt") -RedirectStandardError (Join-Path $Out "$logName.err.txt")
    $null = $p.Handle  # sem isso o PowerShell 5.1 perde o ExitCode
    if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
        try { $p.Kill() } catch {}
        Write-Host "TIMEOUT em $tool apos $TimeoutMin min" -ForegroundColor Red; Exit-Script 2
    }
    return $p.ExitCode
}

$sw = [Diagnostics.Stopwatch]::StartNew()
$code = Invoke-Tool 'vivado' @('-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', (& $fwd $Tcl),
                              '-tclargs', (& $fwd $Dcp), 'program_bytes.mem', 'data.mem', $modo, $(if ($Sim) { 'sim' } else { 'nosim' }),
                              (& $fwd $BaseMem), $Mem.ImemPalavras, $Mem.DmemPalavras) 'stdout'
$sw.Stop()
$log = Get-Content (Join-Path $Out 'vivado.log') -ErrorAction SilentlyContinue
$log | Where-Object { $_ -match '^TROCA:' } | ForEach-Object { Write-Host ($_ -replace '^TROCA:\s*', '') }
if ($code -ne 0 -or -not ($log -match '^TROCA: OK')) {
    Write-Host "Vivado falhou (codigo $code). Erros:" -ForegroundColor Red
    $log | Where-Object { $_ -match '^ERROR|^CRITICAL' } | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
    $log | Select-Object -Last 8 | ForEach-Object { Write-Host "  | $_" }   # erro do Tcl (sem prefixo ERROR)
    Write-Host "  log: $(Join-Path $Out 'vivado.log')"
    Exit-Script 2
}
Write-Host ("Vivado (troca{0}): {1:N1} s" -f $(if ($CheckOnly) { ', so check' } else { ' + write_bitstream' }), $sw.Elapsed.TotalSeconds)
if (-not $CheckOnly) { Write-Host "bitstream: $(Join-Path $Out 'top_core.bit')" }

if ($Sim) {
    # Netlist funcsim + tb_netlist_program sem reset (parte do estado da configuracao, como na placa).
    $tb   = Join-Path $Srcs 'sim_1\new\tb_netlist_program.sv'
    $glbl = (Resolve-Path (Join-Path $VivadoBin '..\data\verilog\src\glbl.v')).Path
    $ok = (Invoke-Tool 'xvlog' @('top_core_funcsim.v', $glbl) 'compile_v') -eq 0
    $ok = $ok -and ((Invoke-Tool 'xvlog' @('--sv', $tb) 'compile_sv') -eq 0)
    $ok = $ok -and ((Invoke-Tool 'xelab' @('--relax', '-L', 'unisims_ver', '--generic_top', '"USE_RESET=0"',
                                          'tb_netlist_program', 'glbl', '-s', 'netlist_sim') 'elaborate') -eq 0)
    if ($ok) { $null = Invoke-Tool 'xsim' @('netlist_sim', '-R') 'simulate' }
    $txt = Get-Content (Join-Path $Out 'simulate.txt') -Raw -ErrorAction SilentlyContinue
    $txt -split "`r?`n" | Where-Object { $_ -match '\[PASS\]|\[FAIL\]|ERROR' } | ForEach-Object { Write-Host "netlist: $_" }
    if (-not ($ok -and $txt -match 'STATUS: SUCCESS')) {
        Write-Host "Simulacao do netlist FALHOU (logs em $Out)" -ForegroundColor Red; Exit-Script 1
    }
    Write-Host 'Simulacao do netlist: PASS' -ForegroundColor Green
}
Exit-Script 0
} finally { Stop-Registro }
