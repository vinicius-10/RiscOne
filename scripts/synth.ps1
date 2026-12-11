<#
.SYNOPSIS
    Sintetiza (e implementa) o top_core no Vivado em modo batch, sem usar nem alterar o .xpr,
    e resume timing e area. Ferramenta de medicao para otimizar o circuito.

.EXAMPLE
    .\scripts\synth.ps1                       # sintese + place + route, saida em build/synth/atual/
    .\scripts\synth.ps1 -Tag antes_regfile    # guarda numa pasta propria (comparar A/B)
    .\scripts\synth.ps1 -SynthOnly            # so sintese (rapido; timing apenas estimado)
    .\scripts\synth.ps1 -Tag teste -PhysOpt   # acrescenta phys_opt_design entre place e route
    .\scripts\synth.ps1 -Tag teste -PlaceDirective Explore -RouteDirective Explore   # diretivas da ferramenta
    .\scripts\synth.ps1 -Tag teste -MaxEffort # esforco maximo (= estrategia Performance_ExplorePostRoutePhysOpt
                                              #   da GUI com opt_design ExploreWithRemap)
    .\scripts\synth.ps1 -Tag base -SaveDcp    # grava tambem o checkpoint roteado (top_core_routed.dcp),
                                              #   base do scripts/trocar_programa.ps1
    .\scripts\synth.ps1 -Tag base -App leds -Bitstream   # tambem o .bit (top_core.bit) com o programa -App;
                                                         #   implica -SaveDcp
    .\scripts\synth.ps1 -Compare              # tabela com o historico de execucoes
    .\scripts\synth.ps1 -Tag base -ParseOnly  # refaz o resumo de um run existente (sem Vivado)

.NOTES
    Le as fontes de sources_1/new e o XDC de constrs_1 diretamente (non-project mode).
    Saida em build/synth/<Tag>/ (ignorado pelo git):
      resumo.txt, timing.rpt (timing summary com 10 piores caminhos), paths.rpt (20 caminhos em
      tabela), util.rpt, util_hier.rpt (area por modulo), vivado.log,
      familias.txt / familias_det.txt (pior folga por familia de caminho, de scripts/familias.tcl)
    Cada execucao acrescenta uma linha em build/synth/historico.csv.
    Com -Bitstream: top_core.bit (gerado mesmo com o timing violado), linha "Bitstream:" no resumo e
    "bitstream: <caminho>" no fim do console.
    Antes de rodar, confere o core.sv e o tb_core.sv com o tamanho das memorias do processador.json
    (memorias.*.palavras; erro sem apagar nada se nao bater ou faltar). A ultima linha do resumo.txt
    (so do arquivo) e "memorias imem=<palavras> dmem=<palavras>", lida do vivado.log.
    Codigo de saida: 0 se o timing fecha (WNS >= 0), 1 se viola, 2 se o Vivado falhou (inclusive o
    write_bitstream).
#>
param(
    [string]$Tag = 'atual',
    [switch]$SynthOnly,
    [switch]$PhysOpt,            # roda phys_opt_design depois do place (replicacao de fanout alto)
    [string]$SynthDirective = '', # -directive do synth_design (ex.: PerformanceOptimized)
    [string]$PlaceDirective = '', # -directive do place_design (ex.: Explore, ExtraTimingOpt)
    [string]$RouteDirective = '', # -directive do route_design (ex.: Explore)
    [switch]$MaxEffort,          # opt ExploreWithRemap, place/phys_opt/route Explore e phys_opt depois do route
    [switch]$Compare,
    [switch]$ParseOnly,          # rele os relatorios de build/synth/<Tag> sem rodar o Vivado
    [switch]$SaveDcp,            # grava build/synth/<Tag>/top_core_routed.dcp (base do trocar_programa.ps1)
    [switch]$Bitstream,          # depois do route, write_bitstream -> build/synth/<Tag>/top_core.bit (implica -SaveDcp)
    # Programa carregado nas memorias. A sintese otimiza o core PARA ESSE PROGRAMA (a IMEM e
    # uma ROM conhecida): programa pequeno => logica nao usada e removida e o resultado nao
    # representa o processador. 'placa' = .mem de sources_1/imports/new (o que vai para a placa);
    # outro nome = software/apps/<nome> compilado com build_sw.ps1.
    [string]$App = 'selftest',
    [string]$Part = 'xc7a100tcsg324-1',
    [string]$Top = 'top_core',
    [int]$TimeoutMin = 60,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root   = Split-Path -Parent $PSScriptRoot
$PastaSrcs = Get-PastaSrcs   # <projeto do Vivado>.srcs (docs/CONTRATO_SCRIPTS.md)
$Rtl    = Join-Path $PastaSrcs 'sources_1\new'
$MemDir = Join-Path $PastaSrcs 'sources_1\imports\new'
$Xdc    = Join-Path $PastaSrcs 'constrs_1\imports\constraints\Nexys-A7-100T-Master.xdc'
$Base   = Join-Path $Root 'build\synth'
$Hist   = Join-Path $Base 'historico.csv'

if ($Compare) {
    if (-not (Test-Path $Hist)) { Write-Host 'Sem historico ainda.'; exit 0 }
    Import-Csv $Hist | Format-Table -AutoSize
    exit 0
}

Start-Registro 'synth' $PSBoundParameters $(if ($ParseOnly) { $null } else { Join-Path $Base "$Tag\vivado.log" })
try {   # ate o fim do script; o finally fecha o registro de execucao (build/execucoes)
if ($Bitstream -and $SynthOnly) { Write-Error '-Bitstream precisa do place e route: nao use junto com -SynthOnly' }
if ($Bitstream) { $SaveDcp = $true }   # a base nova tambem serve para trocar o programa depois
# core.sv e tb_core.sv com o tamanho das memorias do processador.json (antes de apagar a pasta da tag)
if (-not $ParseOnly) { Assert-MemoriasRtl (Get-Memorias) }

# Ordem: packages antes dos modulos que os importam.
$Pkgs = 'opcode_pkg', 'func3_pkg', 'func7_pkg', 'alu_pkg', 'branch_pkg', 'mem_pkg'
$Mods = 'alu', 'control_unit', 'imm_gen', 'register_file', 'decoder', 'execution',
        'instruction_memory', 'search', 'data_memory', 'write_back', 'core', 'display_hex', 'top_core'
$Srcs = @($Pkgs + $Mods | ForEach-Object { (Join-Path $Rtl "$_.sv") -replace '\\', '/' })

$FamTcl = (Join-Path $PSScriptRoot 'familias.tcl') -replace '\\', '/'
$Out = Join-Path $Base $Tag
$sw = [Diagnostics.Stopwatch]::StartNew()
if ($ParseOnly) {
    if (-not (Test-Path (Join-Path $Out 'timing.rpt'))) { Write-Error "Nada para reler em $Out" }
    $p = [pscustomobject]@{ ExitCode = 0 }
} else {
New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Force | Remove-Item -Recurse -Force
# $readmemh resolve caminhos relativos ao diretorio de execucao do Vivado.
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
Set-Content -Path (Join-Path $Out 'app.txt') -Value $App -Encoding ascii

# Esforco maximo: o phys_opt depois do route e o que mais rende (replica e reposiciona
# celulas dos caminhos criticos ja roteados).
$optDirective = ''
$postRoutePhysOpt = ''
if ($MaxEffort) {
    $optDirective = 'ExploreWithRemap'
    if (-not $PlaceDirective) { $PlaceDirective = 'Explore' }
    if (-not $RouteDirective) { $RouteDirective = 'Explore' }
    $postRoutePhysOpt = 'phys_opt_design -directive Explore'
}
$physOptCmd = if ($MaxEffort) { 'phys_opt_design -directive Explore' } elseif ($PhysOpt) { 'phys_opt_design' } else { '' }
function Directive([string]$d) { if ($d) { " -directive $d" } else { '' } }
# write_bitstream por ultimo: os relatorios ficam prontos antes dele.
$bitCmd = if ($Bitstream) {
    "set t0 [clock milliseconds]`nwrite_bitstream -force ${Top}.bit`nputs `"BITSTREAM: [expr {([clock milliseconds] - `$t0) / 1000.0}] s`""
} else { '' }
$impl = if ($SynthOnly) { '' } else { @"
opt_design$(Directive $optDirective)
place_design$(Directive $PlaceDirective)
$physOptCmd
route_design$(Directive $RouteDirective)
$postRoutePhysOpt
$(if ($SaveDcp) { "write_checkpoint -force ${Top}_routed.dcp" })
"@ }

$tcl = @"
set_param general.maxThreads 8
read_verilog -sv {$($Srcs -join ' ')}
read_xdc {$($Xdc -replace '\\', '/')}
synth_design -top $Top -part $Part$(Directive $SynthDirective)
$impl
report_timing_summary -max_paths 10 -file timing.rpt
report_timing -max_paths 20 -nworst 1 -path_type summary -file paths.rpt
report_utilization -file util.rpt
report_utilization -hierarchical -hierarchical_depth 4 -file util_hier.rpt
report_methodology -file methodology.rpt
report_power -file power.rpt
source {$FamTcl}
$bitCmd
"@
Set-Content -Path (Join-Path $Out 'run.tcl') -Value $tcl -Encoding ascii

$etapa = if ($SynthOnly) { 'sintese' } elseif ($Bitstream) { 'sintese + place + route + bitstream' } else { 'sintese + place + route' }
Write-Host "Vivado ($etapa) em $Out ..."
$p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') `
    -ArgumentList '-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', 'run.tcl' `
    -WorkingDirectory $Out -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $Out 'stdout.txt') -RedirectStandardError (Join-Path $Out 'stderr.txt')
$null = $p.Handle
if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
    try { $p.Kill() } catch {}
    Write-Host "TIMEOUT apos $TimeoutMin min" -ForegroundColor Red; Exit-Script 2
}
}
$sw.Stop()
if ($ParseOnly) {
    $SynthOnly = -not (Select-String -Path (Join-Path $Out 'run.tcl') -Pattern 'route_design' -Quiet)
    $MaxEffort = [bool](Select-String -Path (Join-Path $Out 'run.tcl') -Pattern 'ExploreWithRemap' -Quiet)
    $Bitstream = [bool](Select-String -Path (Join-Path $Out 'run.tcl') -Pattern 'write_bitstream' -Quiet)
}

$log = Get-Content (Join-Path $Out 'vivado.log') -ErrorAction SilentlyContinue
$timingFile = Join-Path $Out 'timing.rpt'
if ($p.ExitCode -ne 0 -or -not (Test-Path $timingFile)) {
    Write-Host "Vivado falhou (codigo $($p.ExitCode)). Erros:" -ForegroundColor Red
    $log | Where-Object { $_ -match '^ERROR' } | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
    Write-Host "  log: $(Join-Path $Out 'vivado.log')"
    Exit-Script 2
}
$bitFile = Join-Path $Out "$Top.bit"
if ($Bitstream -and -not (Test-Path $bitFile)) {
    Write-Host "write_bitstream nao gerou $bitFile" -ForegroundColor Red
    Write-Host "  log: $(Join-Path $Out 'vivado.log')"
    Exit-Script 2
}

# ---- timing ---------------------------------------------------------------------
$t = Get-Content $timingFile
$period = $null
foreach ($l in $t) { if ($l -match '^\S+\s+\{[\d.\s]+\}\s+([\d.]+)\s+[\d.]+\s*$') { $period = [double]$Matches[1]; break } }
# Primeira linha numerica depois do cabecalho "Design Timing Summary".
$i = [array]::FindIndex([string[]]$t, [Predicate[string]]{ param($x) $x -match 'Design Timing Summary' })
while ($i -lt $t.Count -and $t[$i] -notmatch '^\s+-?[\d.]+\s+-?[\d.]+\s+\d+') { $i++ }
$vals = ($t[$i].Trim() -split '\s+')
$wns = [double]$vals[0]; $tns = [double]$vals[1]; $failEp = [int]$vals[2]; $whs = [double]$vals[4]
$fmax = if ($period) { [math]::Round(1000 / ($period - $wns), 1) } else { $null }

# Piores caminhos de setup (bloco "Max Delay Paths").
$paths = @(); $cur = $null; $inMax = $false
foreach ($l in $t) {
    if ($l -match '^Max Delay Paths') { $inMax = $true; continue }
    if ($l -match '^Min Delay Paths') { $inMax = $false }
    if (-not $inMax) { continue }
    if ($l -match '^Slack.*?:\s+(-?[\d.]+)ns') { $cur = [ordered]@{ Slack = [double]$Matches[1] }; $paths += $cur }
    elseif ($cur -and $l -match '^\s+Source:\s+(\S+)') { $cur.Origem = $Matches[1] }
    elseif ($cur -and $l -match '^\s+Destination:\s+(\S+)') { $cur.Destino = $Matches[1] }
    elseif ($cur -and $l -match '^\s+Data Path Delay:\s+([\d.]+)ns\s+\(logic ([\d.]+)ns.*route ([\d.]+)ns') {
        $cur.Atraso = [double]$Matches[1]; $cur.Logica = [double]$Matches[2]; $cur.Roteamento = [double]$Matches[3]
    }
    elseif ($cur -and $l -match '^\s+Logic Levels:\s+(\d+)\s*(\(.*\))?') { $cur.Niveis = "$($Matches[1]) $($Matches[2])" }
}

# ---- area -------------------------------------------------------------------------
$u = Get-Content (Join-Path $Out 'util.rpt')
function UtilVal([string]$name) {
    foreach ($l in $u) { if ($l -match "^\|\s*$([regex]::Escape($name))\s*\|\s*([\d.]+)") { return $Matches[1] } }
    return '0'
}
$luts = UtilVal 'Slice LUTs'; if ($luts -eq '0') { $luts = UtilVal 'Slice LUTs*' }
$lutram = UtilVal 'LUT as Memory'
$ffs  = UtilVal 'Slice Registers'
$bram = UtilVal 'Block RAM Tile'
$dsp  = UtilVal 'DSPs'
$f7   = UtilVal 'F7 Muxes'
$f8   = UtilVal 'F8 Muxes'

# Consumo (report_power vetorless: taxas de chaveamento padrao do Vivado, sem
# simulacao; serve para comparar versoes, nao como valor absoluto).
$pwrFile = Join-Path $Out 'power.rpt'
$pwr = if (Test-Path $pwrFile) { Get-Content $pwrFile } else { @() }
function PwrVal([string]$name) {
    foreach ($l in $pwr) { if ($l -match "^\|\s*$([regex]::Escape($name))\s*\|\s*([\d.]+)") { return $Matches[1] } }
    return '-'
}

# Latches inferidos e avisos criticos (no log da sintese).
$latches  = @($log | Where-Object { $_ -match 'Synth 8-327|inferring latch' })
$critWarn = @($log | Where-Object { $_ -match '^CRITICAL WARNING' })

# Regras violadas no report_methodology (tabela "| ID | Severity | Description | Violations |").
$meth = @()
$methFile = Join-Path $Out 'methodology.rpt'
if (Test-Path $methFile) {
    foreach ($l in Get-Content $methFile) {
        if ($l -match '^\|\s*([A-Z]+-\d+)\s*\|\s*([\w ]+?)\s*\|\s*(.+?)\s*\|\s*(\d+)\s*\|') {
            $meth += [pscustomobject]@{ Id = $Matches[1]; Sev = $Matches[2]; Desc = $Matches[3]; N = [int]$Matches[4] }
        }
    }
}

# ---- resumo -------------------------------------------------------------------------
$etapaRpt = if ($SynthOnly) { 'pos-sintese (estimativa, sem roteamento)' } elseif ($MaxEffort) { 'pos-roteamento, esforco maximo' } else { 'pos-roteamento' }
$r = New-Object System.Collections.Generic.List[string]
$appUsed = if (Test-Path (Join-Path $Out 'app.txt')) { (Get-Content (Join-Path $Out 'app.txt')).Trim() } else { 'placa' }
$r.Add("Tag: $Tag  |  programa: $appUsed  |  $etapaRpt  |  $([math]::Round($sw.Elapsed.TotalMinutes,1)) min")
$r.Add(('Timing: periodo {0} ns | WNS {1} ns | TNS {2} ns | endpoints violando {3} | WHS {4} ns | Fmax estimada {5} MHz' -f $period, $wns, $tns, $failEp, $whs, $fmax))
$r.Add("Area: LUTs $luts (LUTRAM $lutram) | FFs $ffs | BRAM $bram | DSP $dsp | F7 $f7 | F8 $f8")
$r.Add("Consumo (estimativa vetorless): total $(PwrVal 'Total On-Chip Power (W)') W | dinamico $(PwrVal 'Dynamic (W)') W | estatico $(PwrVal 'Device Static (W)') W (ver power.rpt)")
$r.Add("Latches inferidos: $($latches.Count) | CRITICAL WARNINGs: $($critWarn.Count)")
if ($Bitstream) {
    $tBit = ($log | Where-Object { $_ -match '^BITSTREAM: ([\d.]+) s' } | Select-Object -First 1) -replace '^BITSTREAM: ([\d.]+) s.*', '$1'
    $r.Add("Bitstream: $bitFile (write_bitstream $tBit s)")
}
if (Test-Path $methFile) {
    $r.Add("Methodology: $($meth.Count) regras violadas (ver methodology.rpt)")
    foreach ($m in $meth) { $r.Add(("   {0} [{1}] {2}: {3}" -f $m.Id, $m.Sev, $m.Desc, $m.N)) }
}
$r.Add('')
$r.Add('Piores caminhos (setup):')
$n = 0
foreach ($pp in $paths | Select-Object -First 5) {
    $n++
    $r.Add(('{0}. slack {1} ns | atraso {2} ns (logica {3} / roteamento {4}) | niveis {5}' -f $n, $pp.Slack, $pp.Atraso, $pp.Logica, $pp.Roteamento, $pp.Niveis))
    $r.Add("   de:   $($pp.Origem)")
    $r.Add("   para: $($pp.Destino)")
}
foreach ($l in $latches | Select-Object -First 5) { $r.Add("LATCH: $l") }
foreach ($l in $critWarn | Select-Object -First 5) { $r.Add("$l") }
$famFile = Join-Path $Out 'familias.txt'
if (Test-Path $famFile) {
    $r.Add('')
    $r.Add('Pior folga por familia (ns; detalhe em familias_det.txt):')
    foreach ($l in Get-Content $famFile) { $r.Add("   $l") }
}
$r.Add('')
$r.Add('Area por modulo: util_hier.rpt | caminhos: timing.rpt, paths.rpt, familias_det.txt | log: vivado.log')

# Tamanho das memorias da base (palavras), so no resumo.txt (nao no console): MEM_DEPTH com que o
# Vivado sintetizou instruction_memory e data_memory, lido do vivado.log (vale no -ParseOnly). Sem
# ele no log a linha nao e escrita (a extensao do VS Code trata como "tamanho desconhecido").
function Get-MemDepthLog([string]$Modulo) {
    $em = $false
    foreach ($l in $log) {
        if ($l -match "(?<!done )synthesizing module '$Modulo'") { $em = $true; continue }
        if ($em -and $l -match "^\s*Parameter MEM_DEPTH bound to: 32'sb([01]+)") { return [Convert]::ToInt64($Matches[1], 2) }
        if ($em -and $l -match 'synthesizing module') { return $null }
    }
    $null
}
$arqResumo = @($r)
$wImem = Get-MemDepthLog 'instruction_memory'
$wDmem = Get-MemDepthLog 'data_memory'
if ($wImem -and $wDmem) { $arqResumo += "memorias imem=$wImem dmem=$wDmem" }
[IO.File]::WriteAllLines((Join-Path $Out 'resumo.txt'), $arqResumo, (New-Object System.Text.UTF8Encoding $false))
$r | ForEach-Object { Write-Host $_ }
if ($Bitstream) { Write-Host "bitstream: $bitFile" }

# ---- historico ------------------------------------------------------------------------
$row = [pscustomobject]@{
    Data = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Tag = $Tag; Programa = $appUsed; Etapa =$(if ($SynthOnly) { 'synth' } elseif ($MaxEffort) { 'route-max' } else { 'route' })
    WNS = $wns; TNS = $tns; Fmax_MHz = $fmax; LUTs = $luts; FFs = $ffs; BRAM = $bram; DSP = $dsp; Latches = $latches.Count
}
$row | Export-Csv -Path $Hist -Append -NoTypeInformation -Encoding UTF8

Exit-Script ([int]($wns -lt 0))
} finally { Stop-Registro }
