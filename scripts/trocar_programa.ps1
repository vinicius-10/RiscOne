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
    Codigo de saida: 0 se tudo deu certo, 1 se a simulacao falhou, 2 se o Vivado falhou.
#>
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$App,                 # software/apps/<App> (compilado com build_sw.ps1) ou 'placa' (.mem instalados)
    [string]$Base,                # tag do synth.ps1 -SaveDcp (build/synth/<Base>/top_core_routed.dcp)
    [string]$Run,                 # ou: run de implementacao do projeto (ex.: impl_3), em vez de -Base
    [switch]$CheckOnly,           # so confere cobertura e leitura de volta, sem write_bitstream
    [switch]$Sim,                 # gera o netlist funcsim e roda o tb_netlist_program nele
    [int]$TimeoutMin = 30,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root   = Split-Path -Parent $PSScriptRoot
$Srcs   = Get-PastaSrcs   # <projeto do Vivado>.srcs (docs/CONTRATO_SCRIPTS.md)
$MemDir = Join-Path $Srcs 'sources_1\imports\new'
$Out    = Join-Path $Root "build\programa\$App"
$Tcl    = Join-Path $PSScriptRoot 'trocar_programa.tcl'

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

$modo = if ($CheckOnly) { 'check' } else { 'bit' }
$fwd = { param($x) $x -replace '\\', '/' }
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
