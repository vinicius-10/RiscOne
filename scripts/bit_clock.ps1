<#
.SYNOPSIS
    Gera o bitstream de laboratorio com o core em outra frequencia: top_core_mmcm (top_core + MMCM),
    sem usar nem alterar o .xpr. Ferramenta dos testes em laboratorio (medicao do clock e overclock).

.EXAMPLE
    .\scripts\bit_clock.ps1 -MHz 20                      # toggle_clock a 20 MHz -> build/lab/20mhz_toggle_clock/
    .\scripts\bit_clock.ps1 -MHz 10 -App autoteste_perifericos
    .\scripts\bit_clock.ps1 -MHz 105 -Tag degrau_105     # pasta propria
    .\scripts\bit_clock.ps1 -MHz 20 -Calc                # so mostra o MMCM escolhido (sem Vivado)

.NOTES
    Plano: docs/planos/2026-12-13-clock-mmcm-laboratorio.md. Script de laboratorio: nao faz parte do
    contrato com a extensao do VS Code (docs/CONTRATO_SCRIPTS.md).
    Escolhe MULT_F/DIVCLK/DIV_F do MMCME2 (f = 100 * MULT_F / (DIVCLK * DIV_F)) com o VCO em
    600-1200 MHz e o PFD em 10-450 MHz (Artix-7 -1); passos de 0,125 em MULT_F e DIV_F. Entre as
    opcoes de menor erro, prefere o VCO mais alto (menos jitter). A DRC do Vivado confere as faixas.
    Fontes: as mesmas do synth.ps1 (sources_1/new) + laboratorio/rtl/top_core_mmcm.sv, e o mesmo XDC.
    O programa (-App, compilado com build_sw.ps1) entra pelos .mem copiados para a pasta de saida.
    Saida em build/lab/<Tag>/ (ignorado pelo git; Tag padrao <MHz>mhz_<App>):
      top_core_mmcm.bit, resumo.txt (frequencia real, MMCM, WNS), timing.rpt, util.rpt,
      familias.txt / familias_det.txt, vivado.log, run.tcl.
    O .bit e gerado mesmo com o timing violado (degraus de overclock violam de proposito).
    Programar a placa: .\scripts\programar_placa.ps1 -Bit <caminho do .bit>.
    Codigo de saida: 0 se gerou o .bit, 2 se o Vivado (ou o build do programa) falhou.
#>
param(
    [Parameter(Mandatory = $true)]
    [double]$MHz,                 # frequencia desejada do clock do core
    [string]$App = 'toggle_clock',
    [string]$Tag = '',
    [switch]$Calc,                # so calcula o MMCM e sai
    [string]$Part = 'xc7a100tcsg324-1',
    [int]$TimeoutMin = 60,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root   = Split-Path -Parent $PSScriptRoot
$Inv    = [Globalization.CultureInfo]::InvariantCulture

# ---- escolha do MMCM -------------------------------------------------------------
$FIn = 100.0
$best = $null
foreach ($d in 1..10) {
    if ($FIn / $d -lt 10) { break }
    for ($m8 = 16; $m8 -le 512; $m8++) {          # MULT_F = 2,000 .. 64,000 em passos de 0,125
        $vco = $FIn * ($m8 / 8.0) / $d
        if ($vco -lt 600 -or $vco -gt 1200) { continue }
        $o8c = [math]::Round($vco / $MHz * 8)
        foreach ($o8 in ($o8c - 1)..($o8c + 1)) {
            if ($o8 -lt 16 -or $o8 -gt 1024) { continue }   # DIV_F = 2,000 .. 128,000
            $f = $vco / ($o8 / 8.0)
            $err = [math]::Abs($f - $MHz)
            if (-not $best -or $err -lt $best.Err - 1e-9 -or ([math]::Abs($err - $best.Err) -le 1e-9 -and [math]::Abs($vco - 1000) -lt [math]::Abs($best.Vco - 1000))) {
                $best = [pscustomobject]@{ M = $m8 / 8.0; D = $d; O = $o8 / 8.0; Vco = $vco; F = $f; Err = $err }
            }
        }
    }
}
if (-not $best) { Write-Error "Sem configuracao de MMCM para $MHz MHz" }
function Fmt([double]$x, [string]$f = '0.000') { $x.ToString($f, $Inv) }
$ppm = ($best.F - $MHz) / $MHz * 1e6
Write-Host ("MMCM: MULT_F={0} DIVCLK={1} DIV_F={2} | VCO {3} MHz | clock {4} MHz (pedido {5}, {6} ppm)" -f `
    (Fmt $best.M), $best.D, (Fmt $best.O), (Fmt $best.Vco '0.0'), (Fmt $best.F '0.0000'), (Fmt $MHz '0.###'), (Fmt $ppm '0'))
if ($Calc) { exit 0 }

# ---- fontes e programa ------------------------------------------------------------
Assert-MemoriasRtl (Get-Memorias)
$PastaSrcs = Get-PastaSrcs
$Rtl  = Join-Path $PastaSrcs 'sources_1\new'
$Xdc  = Join-Path $PastaSrcs 'constrs_1\imports\constraints\Nexys-A7-100T-Master.xdc'
$Top  = 'top_core_mmcm'
$TopSv = Join-Path $Root "laboratorio\rtl\$Top.sv"
# Mesma lista e ordem do synth.ps1 (packages antes dos modulos que os importam).
$Pkgs = 'opcode_pkg', 'func3_pkg', 'func7_pkg', 'alu_pkg', 'branch_pkg', 'mem_pkg'
$Mods = 'alu', 'control_unit', 'imm_gen', 'register_file', 'decoder', 'execution',
        'instruction_memory', 'search', 'data_memory', 'write_back', 'core', 'display_hex', 'top_core'
$Srcs = @($Pkgs + $Mods | ForEach-Object { (Join-Path $Rtl "$_.sv") -replace '\\', '/' }) + @($TopSv -replace '\\', '/')

if (-not $Tag) { $Tag = '{0}mhz_{1}' -f (Fmt $MHz '0.###').Replace('.', 'p'), $App }
$Out = Join-Path $Root "build\lab\$Tag"
New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Force | Remove-Item -Recurse -Force

$swLog = Join-Path $Out 'build_sw.txt'
if ((Invoke-BuildSw $App $swLog) -ne 0) {
    Get-BuildSwErro $swLog | ForEach-Object { Write-Host "  $_" }
    Write-Host "build_sw.ps1 $App falhou (ver $swLog)" -ForegroundColor Red; exit 2
}
Copy-Item (Join-Path $Root "software\build\$App\*.mem") $Out   # $readmemh relativo ao diretorio do Vivado

# ---- Tcl: sintese -> (ponto de insercao de debug) -> implementacao -> bitstream ----------
$FamTcl = (Join-Path $PSScriptRoot 'familias.tcl') -replace '\\', '/'
$generic = "-generic {MULT_F=$(Fmt $best.M)} -generic {DIVCLK=$($best.D)} -generic {DIV_F=$(Fmt $best.O)}"
$tcl = @"
set_param general.maxThreads 8
read_verilog -sv {$($Srcs -join ' ')}
read_xdc {$($Xdc -replace '\\', '/')}
# ---- sintese
synth_design -top $Top -part $Part $generic
# O Pblock do XDC procura core_inst na raiz (top_core); aqui o core fica em top_inst/.
if {[llength [get_pblocks -quiet pb_core]]} { add_cells_to_pblock [get_pblocks pb_core] [get_cells top_inst/core_inst] }
# ---- ponto de insercao de debug (ILA): vazio nesta etapa
# ---- implementacao
opt_design
place_design
route_design
report_clocks -file clocks.rpt
report_timing_summary -max_paths 10 -file timing.rpt
report_utilization -file util.rpt
source {$FamTcl}
# ---- bitstream
write_bitstream -force $Top.bit
"@
Set-Content -Path (Join-Path $Out 'run.tcl') -Value $tcl -Encoding ascii

Write-Host "Vivado (sintese + place + route + bitstream) em $Out ..."
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') `
    -ArgumentList '-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', 'run.tcl' `
    -WorkingDirectory $Out -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $Out 'stdout.txt') -RedirectStandardError (Join-Path $Out 'stderr.txt')
$null = $p.Handle
if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
    try { $p.Kill() } catch {}
    Write-Host "TIMEOUT apos $TimeoutMin min" -ForegroundColor Red; exit 2
}
$sw.Stop()

$bit = Join-Path $Out "$Top.bit"
$timingFile = Join-Path $Out 'timing.rpt'
if ($p.ExitCode -ne 0 -or -not (Test-Path $bit) -or -not (Test-Path $timingFile)) {
    Write-Host "Vivado falhou (codigo $($p.ExitCode)). Erros:" -ForegroundColor Red
    Get-Content (Join-Path $Out 'vivado.log') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^ERROR' } |
        Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
    Write-Host "  log: $(Join-Path $Out 'vivado.log')"
    exit 2
}

# ---- resumo ------------------------------------------------------------------------
$t = Get-Content $timingFile
# Periodo do clock gerado pelo MMCM (linha da Clock Summary com o nome do pino CLKOUT0).
$period = $null
foreach ($l in $t) { if ($l -match '^\s*clk_mmcm\S*\s+\{[\d.\s]+\}\s+([\d.]+)\s+([\d.]+)\s*$') { $period = [double]::Parse($Matches[1], $Inv); break } }
$i = [array]::FindIndex([string[]]$t, [Predicate[string]]{ param($x) $x -match 'Design Timing Summary' })
while ($i -lt $t.Count -and $t[$i] -notmatch '^\s+-?[\d.]+\s+-?[\d.]+\s+\d+') { $i++ }
$vals = ($t[$i].Trim() -split '\s+')
$wns = [double]::Parse($vals[0], $Inv); $tns = [double]::Parse($vals[1], $Inv); $whs = [double]::Parse($vals[4], $Inv)
$fmax = if ($period) { 1000 / ($period - $wns) } else { $null }
$fam = Join-Path $Out 'familias.txt'

$resumo = @(
    "Bitstream de laboratorio ($Top) - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    "Programa: $App"
    "Clock pedido: $(Fmt $MHz '0.###') MHz | MMCM: MULT_F=$(Fmt $best.M) DIVCLK=$($best.D) DIV_F=$(Fmt $best.O) | VCO $(Fmt $best.Vco '0.0') MHz"
    "Clock configurado: $(Fmt $best.F '0.0000') MHz ($(Fmt $ppm '0') ppm do pedido)"
    "Timing: periodo $(if ($period) { Fmt $period } else { '?' }) ns | WNS $(Fmt $wns) ns | TNS $(Fmt $tns) ns | WHS $(Fmt $whs) ns | Fmax estimada $(if ($fmax) { Fmt $fmax '0.0' } else { '?' }) MHz"
    "Tempo do Vivado: $(Fmt $sw.Elapsed.TotalMinutes '0.0') min"
    "Bitstream: $bit"
)
if (Test-Path $fam) { $resumo += ''; $resumo += Get-Content $fam }
Set-Content -Path (Join-Path $Out 'resumo.txt') -Value $resumo -Encoding utf8
$resumo[0..6] | ForEach-Object { Write-Host $_ }
if (-not $period) { Write-Host 'AVISO: periodo do clock do MMCM nao encontrado no timing.rpt (conferir clocks.rpt)' -ForegroundColor Yellow }
if ($wns -lt 0) { Write-Host "Timing violado nessa frequencia (WNS $(Fmt $wns) ns)" -ForegroundColor Yellow }
Write-Host "bitstream: $bit"
exit 0
