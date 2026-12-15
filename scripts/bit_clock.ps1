<#
.SYNOPSIS
    Gera o bitstream de laboratorio com o core em outra frequencia: top_core_mmcm (top_core + MMCM),
    sem usar nem alterar o .xpr. Ferramenta dos testes em laboratorio (medicao do clock e overclock).

.EXAMPLE
    .\scripts\bit_clock.ps1 -MHz 20                      # toggle_clock a 20 MHz -> build/lab/20mhz_toggle_clock/
    .\scripts\bit_clock.ps1 -MHz 10 -App autoteste_perifericos
    .\scripts\bit_clock.ps1 -MHz 105 -Tag degrau_105     # pasta propria
    .\scripts\bit_clock.ps1 -MHz 20 -Calc                # so mostra o MMCM escolhido (sem Vivado)
    .\scripts\bit_clock.ps1 -MHz 100 -App autoteste_perifericos -Tag base_autoteste_perifericos
    .\scripts\bit_clock.ps1 -Base base_autoteste_perifericos -MHz 110,120,130   # varredura (mesmo roteamento)

.NOTES
    Plano: docs/planos/2026-12-13-clock-mmcm-laboratorio.md. Script de laboratorio: nao faz parte do
    contrato com a extensao do VS Code (docs/CONTRATO_SCRIPTS.md).
    Escolhe MULT_F/DIVCLK/DIV_F do MMCME2 (f = 100 * MULT_F / (DIVCLK * DIV_F)) com o VCO em
    600-1200 MHz e o PFD em 10-450 MHz (Artix-7 -1); passos de 0,125 em MULT_F e DIV_F. Entre as
    opcoes de menor erro, prefere o VCO mais proximo de 1000 MHz (longe dos limites). A DRC do Vivado
    confere as faixas.
    Fontes: as mesmas do synth.ps1 (sources_1/new) + laboratorio/rtl/top_core_mmcm.sv, e o mesmo XDC.
    O programa (-App, compilado com build_sw.ps1) entra pelos .mem copiados para a pasta de saida.
    Saida em build/lab/<Tag>/ (ignorado pelo git; Tag padrao <MHz>mhz_<App>):
      top_core_mmcm.bit, resumo.txt (frequencia real, MMCM, WNS), timing.rpt, util.rpt,
      familias.txt / familias_det.txt, vivado.log, run.tcl.
      top_core_mmcm_routed.dcp (checkpoint roteado, base da varredura).
    Varredura (-Base <tag>): abre build/lab/<tag>/top_core_mmcm_routed.dcp e, para cada -MHz, so troca
    MULT_F/DIVCLK/DIV_F na celula do MMCM, refaz o STA e grava o .bit, sem place nem route: todos os
    degraus sao o mesmo circuito fisico (mesmo posicionamento e roteamento), so o clock muda. Saida em
    build/lab/<tag>/<f>mhz/ (top_core_mmcm.bit, timing.rpt, clocks.rpt, resumo.txt) e a tabela
    build/lab/<tag>/varredura.txt (frequencia, MMCM, WNS de cada degrau).
    O .bit e gerado mesmo com o timing violado (degraus de overclock violam de proposito).
    Programar a placa: .\scripts\programar_placa.ps1 -Bit <caminho do .bit>.
    Codigo de saida: 0 se gerou o(s) .bit, 2 se o Vivado (ou o build do programa) falhou.
#>
param(
    [Parameter(Mandatory = $true)]
    [string[]]$MHz,               # frequencia(s) do clock do core, ex.: 100 ou 110,120 (varias so com -Base)
    [string]$App = 'toggle_clock',
    [string]$Base = '',           # varredura: tag de um build anterior (build/lab/<Base>/)
    [string]$Tag = '',
    [switch]$Calc,                # so calcula o MMCM e sai
    [ValidateSet('maior_esforco', 'extra_timing', 'padrao')]
    [string]$Fluxo = 'maior_esforco',   # diretivas da implementacao (build da base)
    [string]$Part = 'xc7a100tcsg324-1',
    [int]$TimeoutMin = 60,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root   = Split-Path -Parent $PSScriptRoot
$Inv    = [Globalization.CultureInfo]::InvariantCulture

# ---- escolha do MMCM -------------------------------------------------------------
function Fmt([double]$x, [string]$f = '0.000') { $x.ToString($f, $Inv) }
function Get-Mmcm([double]$alvo) {
    $FIn = 100.0
    $best = $null
    foreach ($d in 1..10) {
        if ($FIn / $d -lt 10) { break }
        for ($m8 = 16; $m8 -le 512; $m8++) {          # MULT_F = 2,000 .. 64,000 em passos de 0,125
            $vco = $FIn * ($m8 / 8.0) / $d
            if ($vco -lt 600 -or $vco -gt 1200) { continue }
            $o8c = [math]::Round($vco / $alvo * 8)
            foreach ($o8 in ($o8c - 1)..($o8c + 1)) {
                if ($o8 -lt 16 -or $o8 -gt 1024) { continue }   # DIV_F = 2,000 .. 128,000
                $f = $vco / ($o8 / 8.0)
                $err = [math]::Abs($f - $alvo)
                if (-not $best -or $err -lt $best.Err - 1e-9 -or ([math]::Abs($err - $best.Err) -le 1e-9 -and [math]::Abs($vco - 1000) -lt [math]::Abs($best.Vco - 1000))) {
                    $best = [pscustomobject]@{ M = $m8 / 8.0; D = $d; O = $o8 / 8.0; Vco = $vco; F = $f; Err = $err }
                }
            }
        }
    }
    if (-not $best) { Write-Error "Sem configuracao de MMCM para $alvo MHz" }
    $best | Add-Member Pedido $alvo
    $best | Add-Member Ppm (($best.F - $alvo) / $alvo * 1e6)
    $best
}
function Show-Mmcm($c) {
    Write-Host ("MMCM: MULT_F={0} DIVCLK={1} DIV_F={2} | VCO {3} MHz | clock {4} MHz (pedido {5}, {6} ppm)" -f `
        (Fmt $c.M), $c.D, (Fmt $c.O), (Fmt $c.Vco '0.0'), (Fmt $c.F '0.0000'), (Fmt $c.Pedido '0.###'), (Fmt $c.Ppm '0'))
}

# Periodo do clock do MMCM, WNS, TNS e WHS de um report_timing_summary.
function Read-Timing([string]$arq) {
    $t = Get-Content $arq
    # Periodo do clock gerado pelo MMCM (linha da Clock Summary com o nome do pino CLKOUT0).
    $period = $null
    foreach ($l in $t) { if ($l -match '^\s*clk_mmcm\S*\s+\{[\d.\s]+\}\s+([\d.]+)\s+([\d.]+)\s*$') { $period = [double]::Parse($Matches[1], $Inv); break } }
    $i = [array]::FindIndex([string[]]$t, [Predicate[string]]{ param($x) $x -match 'Design Timing Summary' })
    while ($i -lt $t.Count -and $t[$i] -notmatch '^\s+-?[\d.]+\s+-?[\d.]+\s+\d+') { $i++ }
    $vals = ($t[$i].Trim() -split '\s+')
    $r = [pscustomobject]@{
        Periodo = $period
        Wns = [double]::Parse($vals[0], $Inv); Tns = [double]::Parse($vals[1], $Inv); Whs = [double]::Parse($vals[4], $Inv)
        Fmax = $null
    }
    if ($period) { $r.Fmax = 1000 / ($period - $r.Wns) }
    $r
}
function Format-Timing($r) {
    "Timing: periodo $(if ($r.Periodo) { Fmt $r.Periodo } else { '?' }) ns | WNS $(Fmt $r.Wns) ns | TNS $(Fmt $r.Tns) ns | WHS $(Fmt $r.Whs) ns | Fmax estimada $(if ($r.Fmax) { Fmt $r.Fmax '0.0' } else { '?' }) MHz"
}

# Roda o Vivado em batch no diretorio $dir com o run.tcl dele; devolve o processo (ou $null no timeout).
function Invoke-Vivado([string]$dir) {
    $p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') `
        -ArgumentList '-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', 'run.tcl' `
        -WorkingDirectory $dir -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $dir 'stdout.txt') -RedirectStandardError (Join-Path $dir 'stderr.txt')
    $null = $p.Handle
    if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
        try { $p.Kill() } catch {}
        Write-Host "TIMEOUT apos $TimeoutMin min" -ForegroundColor Red; return $null
    }
    $p
}
function Show-ErroVivado([string]$dir, $p) {
    Write-Host "Vivado falhou (codigo $(if ($p) { $p.ExitCode } else { '?' })). Erros:" -ForegroundColor Red
    Get-Content (Join-Path $dir 'vivado.log') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^ERROR' } |
        Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
    Write-Host "  log: $(Join-Path $dir 'vivado.log')"
}

# Aceita lista separada por virgula tambem via powershell -File (que entrega "110,120" como um texto).
$MHz = @($MHz | ForEach-Object { $_ -split '[,;\s]+' } | Where-Object { $_ } | ForEach-Object { [double]::Parse($_, $Inv) })
if (-not $MHz) { Write-Error 'Informe -MHz' }
if (-not $Base -and $MHz.Count -ne 1) { Write-Error 'Varias frequencias so com -Base (varredura)' }
$Cfgs = @($MHz | ForEach-Object { Get-Mmcm $_ })
$Cfgs | ForEach-Object { Show-Mmcm $_ }
if ($Calc) { exit 0 }
$Top = 'top_core_mmcm'
$fwd = { param($x) $x -replace '\\', '/' }
$Fluxos = @{
    # O fluxo com que o retangulo do Pblock foi achado (scripts/busca_pblock.py, run maior_esforco da GUI).
    maior_esforco = "opt_design -directive Explore`nplace_design -directive Explore`nphys_opt_design -directive Explore`nroute_design -directive Explore -tns_cleanup`nphys_opt_design -directive Explore"
    extra_timing  = "opt_design`nplace_design -directive ExtraTimingOpt`nphys_opt_design`nroute_design`nphys_opt_design -directive Explore"
    padrao        = "opt_design`nplace_design`nroute_design"
}
# Retangulo do pb_core no XDC (para o resumo).
function Get-PblockXdc([string]$x) {
    $m = Select-String -Path $x -Pattern 'resize_pblock \[get_pblocks pb_core\] -add \{([^}]+)\}' | Select-Object -First 1
    if ($m) { $m.Matches[0].Groups[1].Value } else { '?' }
}
function Tag-Freq([double]$f) { '{0}mhz' -f (Fmt $f '0.###').Replace('.', 'p') }

# ---- varredura: troca so o MMCM no checkpoint roteado da base ---------------------
if ($Base) {
    $BaseDir = Join-Path $Root "build\lab\$Base"
    $Dcp = Join-Path $BaseDir "${Top}_routed.dcp"
    if (-not (Test-Path $Dcp)) { Write-Host "Sem checkpoint roteado: $Dcp (gerar a base com bit_clock.ps1 -MHz <f> -App <app> -Tag $Base)" -ForegroundColor Red; exit 2 }
    $ProgBase = (Get-Content (Join-Path $BaseDir 'resumo.txt') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^Programa:' } | Select-Object -First 1)
    $tclDeg = foreach ($c in $Cfgs) {
        $d = (& $fwd (Join-Path $BaseDir (Tag-Freq $c.Pedido)))
        @"
file mkdir {$d}
set_property -dict {CLKFBOUT_MULT_F $(Fmt $c.M) DIVCLK_DIVIDE $($c.D) CLKOUT0_DIVIDE_F $(Fmt $c.O)} `$mmcm
report_clocks -file {$d/clocks.rpt}
report_timing_summary -max_paths 10 -file {$d/timing.rpt}
write_bitstream -force {$d/$Top.bit}
"@
    }
    $tcl = @"
set_param general.maxThreads 8
open_checkpoint {$(& $fwd $Dcp)}
set mmcm [get_cells -hierarchical -filter {REF_NAME =~ MMCME2*}]
if {[llength `$mmcm] != 1} { error "esperava 1 MMCM, achei [llength `$mmcm]" }
$($tclDeg -join "`n")
"@
    $Out = Join-Path $BaseDir '_varredura'
    New-Item -ItemType Directory -Force $Out | Out-Null
    Get-ChildItem $Out -Force | Remove-Item -Recurse -Force
    Set-Content -Path (Join-Path $Out 'run.tcl') -Value $tcl -Encoding ascii
    Write-Host "Vivado (troca do MMCM + STA + bitstream, $($Cfgs.Count) degraus) sobre $Dcp ..."
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = Invoke-Vivado $Out
    $sw.Stop()
    $tab = @("Varredura sobre $Base ($ProgBase) - $(Get-Date -Format 'yyyy-MM-dd HH:mm') - mesmo posicionamento e roteamento em todos os degraus",
             '', 'f pedida | MULT_F DIVCLK DIV_F | VCO | f configurada | periodo | WNS | TNS | Fmax est. | bitstream')
    $falhou = $false
    foreach ($c in $Cfgs) {
        $d = Join-Path $BaseDir (Tag-Freq $c.Pedido)
        $bit = Join-Path $d "$Top.bit"
        if (-not (Test-Path $bit) -or -not (Test-Path (Join-Path $d 'timing.rpt'))) {
            Write-Host "$(Fmt $c.Pedido '0.###') MHz: sem bitstream" -ForegroundColor Red; $falhou = $true; continue
        }
        $r = Read-Timing (Join-Path $d 'timing.rpt')
        $linhas = @(
            "Bitstream de laboratorio ($Top), degrau da varredura sobre $Base - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            $ProgBase
            "Clock pedido: $(Fmt $c.Pedido '0.###') MHz | MMCM: MULT_F=$(Fmt $c.M) DIVCLK=$($c.D) DIV_F=$(Fmt $c.O) | VCO $(Fmt $c.Vco '0.0') MHz"
            "Clock configurado: $(Fmt $c.F '0.0000') MHz ($(Fmt $c.Ppm '0') ppm do pedido)"
            (Format-Timing $r)
            "Bitstream: $bit"
        )
        Set-Content -Path (Join-Path $d 'resumo.txt') -Value $linhas -Encoding utf8
        $tab += '{0} | {1} {2} {3} | {4} | {5} | {6} | {7} | {8} | {9} | {10}' -f (Fmt $c.Pedido '0.###'), (Fmt $c.M), $c.D, (Fmt $c.O),
            (Fmt $c.Vco '0.0'), (Fmt $c.F '0.0000'), $(if ($r.Periodo) { Fmt $r.Periodo } else { '?' }), (Fmt $r.Wns), (Fmt $r.Tns),
            $(if ($r.Fmax) { Fmt $r.Fmax '0.0' } else { '?' }), $bit
        if (-not $r.Periodo) { Write-Host "AVISO: $(Fmt $c.Pedido '0.###') MHz: periodo do MMCM nao encontrado no timing.rpt" -ForegroundColor Yellow }
    }
    $tab += ''; $tab += "Tempo do Vivado: $(Fmt $sw.Elapsed.TotalMinutes '0.0') min"
    Set-Content -Path (Join-Path $BaseDir 'varredura.txt') -Value $tab -Encoding utf8
    $tab | ForEach-Object { Write-Host $_ }
    if ($falhou -or -not $p -or $p.ExitCode -ne 0) { Show-ErroVivado $Out $p; exit 2 }
    exit 0
}

# ---- fontes e programa ------------------------------------------------------------
$c = $Cfgs[0]
Assert-MemoriasRtl (Get-Memorias)
$PastaSrcs = Get-PastaSrcs
$Rtl  = Join-Path $PastaSrcs 'sources_1\new'
$Xdc  = Join-Path $PastaSrcs 'constrs_1\imports\constraints\Nexys-A7-100T-Master.xdc'
$TopSv = Join-Path $Root "laboratorio\rtl\$Top.sv"
# Mesma lista e ordem do synth.ps1 (packages antes dos modulos que os importam).
$Pkgs = 'opcode_pkg', 'func3_pkg', 'func7_pkg', 'alu_pkg', 'branch_pkg', 'mem_pkg'
$Mods = 'alu', 'control_unit', 'imm_gen', 'register_file', 'decoder', 'execution',
        'instruction_memory', 'search', 'data_memory', 'write_back', 'core', 'display_hex', 'top_core'
$Srcs = @($Pkgs + $Mods | ForEach-Object { (Join-Path $Rtl "$_.sv") -replace '\\', '/' }) + @($TopSv -replace '\\', '/')

if (-not $Tag) { $Tag = '{0}_{1}' -f (Tag-Freq $c.Pedido), $App }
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
$generic = "-generic {MULT_F=$(Fmt $c.M)} -generic {DIVCLK=$($c.D)} -generic {DIV_F=$(Fmt $c.O)}"
$tcl = @"
set_param general.maxThreads 8
read_verilog -sv {$($Srcs -join ' ')}
read_xdc {$($Xdc -replace '\\', '/')}
# ---- sintese
synth_design -top $Top -part $Part $generic
# O XDC poe top_inst/core_inst no pb_core (get_cells -quiet: confere aqui que entrou).
set n_pb [llength [get_cells -quiet -of_objects [get_pblocks pb_core]]]
puts "pb_core: `$n_pb celula(s)"
if {`$n_pb == 0} { error "pb_core vazio: o core nao entrou no Pblock" }
# ---- ponto de insercao de debug (ILA): vazio nesta etapa
# ---- implementacao (fluxo $Fluxo)
$($Fluxos[$Fluxo])
write_checkpoint -force ${Top}_routed.dcp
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
$p = Invoke-Vivado $Out
$sw.Stop()

$bit = Join-Path $Out "$Top.bit"
$timingFile = Join-Path $Out 'timing.rpt'
if (-not $p -or $p.ExitCode -ne 0 -or -not (Test-Path $bit) -or -not (Test-Path $timingFile)) { Show-ErroVivado $Out $p; exit 2 }

# ---- resumo ------------------------------------------------------------------------
$r = Read-Timing $timingFile
$fam = Join-Path $Out 'familias.txt'
$resumo = @(
    "Bitstream de laboratorio ($Top) - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    "Programa: $App"
    "Pblock: $(Get-PblockXdc $Xdc) | fluxo: $Fluxo"
    "Clock pedido: $(Fmt $c.Pedido '0.###') MHz | MMCM: MULT_F=$(Fmt $c.M) DIVCLK=$($c.D) DIV_F=$(Fmt $c.O) | VCO $(Fmt $c.Vco '0.0') MHz"
    "Clock configurado: $(Fmt $c.F '0.0000') MHz ($(Fmt $c.Ppm '0') ppm do pedido)"
    (Format-Timing $r)
    "Tempo do Vivado: $(Fmt $sw.Elapsed.TotalMinutes '0.0') min"
    "Bitstream: $bit"
)
if (Test-Path $fam) { $resumo += ''; $resumo += Get-Content $fam }
Set-Content -Path (Join-Path $Out 'resumo.txt') -Value $resumo -Encoding utf8
$resumo[0..6] | ForEach-Object { Write-Host $_ }
if (-not $r.Periodo) { Write-Host 'AVISO: periodo do clock do MMCM nao encontrado no timing.rpt (conferir clocks.rpt)' -ForegroundColor Yellow }
if ($r.Wns -lt 0) { Write-Host "Timing violado nessa frequencia (WNS $(Fmt $r.Wns) ns)" -ForegroundColor Yellow }
Write-Host "bitstream: $bit"
exit 0
