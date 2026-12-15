<#
.SYNOPSIS
    Teste 1 de laboratorio (ILA x simulacao): gera o bitstream com ILA, a referencia do xsim,
    captura na placa e compara as duas ciclo a ciclo. Sem usar nem alterar o .xpr.

.EXAMPLE
    .\scripts\teste1_ila.ps1 -Bit                      # top_core_ila + ILA a 100 MHz -> .bit, .ltx, sondas.txt
    .\scripts\teste1_ila.ps1 -Sim                      # xsim_ref.csv (200000 ciclos desde a partida)
    .\scripts\teste1_ila.ps1 -Capturar                 # grava, arma no inicio, pede o CPU_RESET, salva e compara
    .\scripts\teste1_ila.ps1 -Capturar -Pc 0x2f4 -Nome grupo3   # gatilho na 1a vez que PC = 0x2f4
    .\scripts\teste1_ila.ps1 -Comparar D:\...\minha.csv [-Pc 0x2f4]  # CSV exportado pela GUI

.NOTES
    Plano: docs/planos/2026-12-13-teste1-ila.md; roteiro em docs/DADOS_LABORATORIO.md secao 3.
    Script de laboratorio: nao faz parte do contrato com a extensao do VS Code.
    Tudo em build/lab/teste1_ila/ (ignorado pelo git):
      -Bit:      top_core_ila.bit, top_core_ila.ltx, sondas.txt (sonda -> bits do sinal), resumo.txt,
                 timing.rpt, util.rpt, top_core_ila_routed.dcp, vivado.log, run.tcl
      -Sim:      sim/xsim_ref.csv (+ logs)
      -Capturar: capturas/<Nome>.csv (dados da ILA) e capturas/<Nome>_comparacao.txt
    Bitstream: top_core_ila (laboratorio/rtl) a 100 MHz direto, core no Pblock pb_core do XDC e a ILA
    fora dele. A ILA e o IP ila_teste1 instanciado no proprio top_core_ila (sondas = sinais internos do
    core por referencia hierarquica, lista em $SondasIla abaixo); o -Bit so gera o IP (em ip/, refeito
    quando a configuracao muda). Profundidade 8192.
    Partida: depois de gravar, o core fica parado em PC = 0 ate o CPU_RESET ser apertado e solto;
    a ILA (armada antes) dispara no primeiro ciclo com espera = 0, igual a 1a linha do xsim_ref.csv.
    Cada captura parte do estado da configuracao, entao -Capturar grava a placa de novo a cada vez.
    Codigo de saida: 0 = ok (comparacao sem divergencias), 1 = divergencias, 2 = falha (Vivado,
    xsim, build), 3 = placa nao encontrada, 4 = ILA nao disparou no tempo.
#>
param(
    [switch]$Bit,
    [switch]$Sim,
    [switch]$Capturar,
    [string]$Comparar = '',       # CSV da ILA (exportado pela GUI ou por -Capturar)
    [string]$Pc = '',             # gatilho por PC (hex), alem de espera = 0
    [string]$Nome = '',           # nome da captura (padrao inicio ou pc_<valor>)
    [int]$Posicao = -1,           # amostras antes do gatilho (padrao 16 no inicio, 1024 com -Pc)
    [int]$Ciclos = 200000,        # ciclos gravados pelo -Sim
    [int]$EsperaMin = 5,          # tempo para apertar o CPU_RESET depois de armar
    [string]$App = 'autoteste_perifericos',
    [ValidateSet('maior_esforco', 'extra_timing', 'padrao')]
    [string]$Fluxo = 'maior_esforco',   # diretivas da implementacao (-Bit)
    [int]$TimeoutMin = 60,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root = Split-Path -Parent $PSScriptRoot
$Out  = Join-Path $Root 'build\lab\teste1_ila'
$Top  = 'top_core_ila'
$Part = 'xc7a100tcsg324-1'
$Prof = 8192
# Sondas da ILA, na ordem dos probes do ila_teste1 no top_core_ila.sv (mudar os dois juntos):
# nome (= coluna do xsim_ref.csv), largura, bit do sinal no bit 0 da sonda.
$SondasIla = @(
    @('pc', 31, 1), @('instr', 32, 0), @('rf_we', 1, 0), @('wb_data', 32, 0), @('mem_we', 1, 0),
    @('rs2', 32, 0), @('espera', 1, 0), @('taken', 1, 0), @('mem_addr', 32, 0), @('mem_io', 1, 0),
    @('mem_width', 2, 0))
$fwd  = { param($x) $x -replace '\\', '/' }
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
if (-not ($Bit -or $Sim -or $Capturar -or $Comparar)) { Write-Host 'Use -Bit, -Sim, -Capturar ou -Comparar <csv>'; exit 2 }

$PcVal = $null
if ($Pc) { $PcVal = [Convert]::ToUInt64(($Pc -replace '^0x', ''), 16) }
if ($Posicao -lt 0) { $Posicao = if ($Pc) { 1024 } else { 16 } }
if (-not $Nome) { $Nome = if ($Pc) { 'pc_{0:x}' -f $PcVal } else { 'inicio' } }

# Fontes: as mesmas do synth.ps1 + o top de laboratorio.
$PastaSrcs = Get-PastaSrcs
$Rtl = Join-Path $PastaSrcs 'sources_1\new'
$Xdc = Join-Path $PastaSrcs 'constrs_1\imports\constraints\Nexys-A7-100T-Master.xdc'
$Pkgs = 'opcode_pkg', 'func3_pkg', 'func7_pkg', 'alu_pkg', 'branch_pkg', 'mem_pkg'
$Mods = 'alu', 'control_unit', 'imm_gen', 'register_file', 'decoder', 'execution',
        'instruction_memory', 'search', 'data_memory', 'write_back', 'core', 'display_hex', 'top_core'
$Srcs = @($Pkgs + $Mods | ForEach-Object { Join-Path $Rtl "$_.sv" }) + @(Join-Path $Root "laboratorio\rtl\$Top.sv")

function Invoke-Proc([string]$exe, [string[]]$argv, [string]$dir, [string]$log, [int]$min) {
    $quoted = $argv | ForEach-Object { if ($_ -match '[\s=]') { "`"$_`"" } else { $_ } }
    $p = Start-Process -FilePath $exe -ArgumentList $quoted -WorkingDirectory $dir -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $dir "$log.txt") -RedirectStandardError (Join-Path $dir "$log.err.txt")
    $null = $p.Handle   # sem isso o PowerShell 5.1 perde o ExitCode
    if (-not $p.WaitForExit($min * 60 * 1000)) { try { $p.Kill() } catch {}; Write-Host "TIMEOUT ($log)" -ForegroundColor Red; return -1 }
    $p.ExitCode
}
function Build-App {
    New-Item -ItemType Directory -Force $Out | Out-Null
    $swLog = Join-Path $Out 'build_sw.txt'
    if ((Invoke-BuildSw $App $swLog) -ne 0) {
        Get-BuildSwErro $swLog | ForEach-Object { Write-Host "  $_" }
        Write-Host "build_sw.ps1 $App falhou (ver $swLog)" -ForegroundColor Red; exit 2
    }
    Join-Path $Root "software\build\$App"
}

# ---- -Bit: IP da ILA -> sintese -> implementacao -> bitstream -------------------------
if ($Bit) {
    Assert-MemoriasRtl (Get-Memorias)
    $appDir = Build-App
    Get-ChildItem $Out -Force -Exclude 'sim', 'capturas', 'ip', 'build_sw.txt' | Remove-Item -Recurse -Force
    Copy-Item (Join-Path $appDir '*.mem') $Out   # $readmemh relativo ao diretorio do Vivado
    # sondas.txt: indice, nome, bits do sinal (usado pelo -Capturar e pelo comparador).
    $mapa = @('# sonda nome bits_do_sinal (bit 0 da sonda primeiro)')
    for ($k = 0; $k -lt $SondasIla.Count; $k++) {
        $n, $w, $b0 = $SondasIla[$k]
        $mapa += "$k $n $((($b0)..($b0 + $w - 1)) -join ',')"
    }
    Set-Content -Path (Join-Path $Out 'sondas.txt') -Value $mapa -Encoding ascii
    # IP da ILA: gerado (e sintetizado fora de contexto) so quando a configuracao muda.
    $ipDir = Join-Path $Out 'ip'
    $ipCfg = "CONFIG.C_NUM_OF_PROBES $($SondasIla.Count) CONFIG.C_DATA_DEPTH $Prof CONFIG.C_INPUT_PIPE_STAGES 2 CONFIG.C_TRIGIN_EN false " +
        (((0..($SondasIla.Count - 1)) | ForEach-Object { "CONFIG.C_PROBE${_}_WIDTH $($SondasIla[$_][1])" }) -join ' ')
    $ipCfgF = Join-Path $ipDir 'config.txt'
    $gerarIp = -not ((Test-Path $ipCfgF) -and ((Get-Content $ipCfgF -Raw).Trim() -eq $ipCfg))
    if ($gerarIp -and (Test-Path $ipDir)) { Remove-Item $ipDir -Recurse -Force }
    if ($gerarIp) { New-Item -ItemType Directory -Force $ipDir | Out-Null }
    $ipTcl = if ($gerarIp) { @"
create_ip -name ila -vendor xilinx.com -library ip -module_name ila_teste1 -dir {$(& $fwd $ipDir)}
set_property -dict [list $ipCfg] [get_ips ila_teste1]
generate_target all [get_ips ila_teste1]
synth_ip [get_ips ila_teste1]
set f [open {$(& $fwd $ipCfgF)} w]; puts `$f {$ipCfg}; close `$f
"@ } else { "read_ip {$(& $fwd (Join-Path $ipDir 'ila_teste1\ila_teste1.xci'))}" }
    $tcl = @"
set_param general.maxThreads 8
create_project -in_memory -part $Part
$ipTcl
read_verilog -sv {$(($Srcs | ForEach-Object { & $fwd $_ }) -join ' ')}
read_xdc {$(& $fwd $Xdc)}
synth_design -top $Top -part $Part
# O XDC poe top_inst/core_inst no pb_core (get_cells -quiet: confere aqui que entrou).
set n_pb [llength [get_cells -quiet -of_objects [get_pblocks pb_core]]]
puts "pb_core: `$n_pb celula(s)"
if {`$n_pb == 0} { error "pb_core vazio: o core nao entrou no Pblock" }

# ILA instanciada no top_core_ila (so na sintese: ifdef SYNTHESIS).
if {![llength [get_cells -quiet ila_inst]]} { error "ila_inst nao sintetizado (falta o IP?)" }

# ---- implementacao (fluxo $Fluxo)
$($Fluxos[$Fluxo])
write_checkpoint -force ${Top}_routed.dcp
report_timing_summary -max_paths 10 -file timing.rpt
report_utilization -file util.rpt
write_debug_probes -force $Top.ltx
write_bitstream -force $Top.bit
"@
    Set-Content -Path (Join-Path $Out 'run.tcl') -Value $tcl -Encoding ascii
    Write-Host "Vivado ($(if ($gerarIp) { 'IP da ILA + ' })sintese + place + route + bitstream) em $Out ..."
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $rc = Invoke-Proc (Join-Path $VivadoBin 'vivado.bat') @('-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', 'run.tcl') $Out 'stdout' $TimeoutMin
    $sw.Stop()
    $bitF = Join-Path $Out "$Top.bit"; $tim = Join-Path $Out 'timing.rpt'
    if ($rc -ne 0 -or -not (Test-Path $bitF) -or -not (Test-Path $tim)) {
        Write-Host "Vivado falhou (codigo $rc). Erros:" -ForegroundColor Red
        Get-Content (Join-Path $Out 'vivado.log') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^ERROR' } | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
        exit 2
    }
    $t = Get-Content $tim
    $i = [array]::FindIndex([string[]]$t, [Predicate[string]]{ param($x) $x -match 'Design Timing Summary' })
    while ($i -lt $t.Count -and $t[$i] -notmatch '^\s+-?[\d.]+\s+-?[\d.]+\s+\d+') { $i++ }
    $v = $t[$i].Trim() -split '\s+'
    $util = Get-Content (Join-Path $Out 'util.rpt') | Where-Object { $_ -match '^\| (Slice LUTs|Slice Registers|Block RAM Tile) ' } |
        ForEach-Object { $c = $_ -split '\|'; '{0}: {1}' -f $c[1].Trim(), $c[2].Trim() } | Select-Object -Unique
    $resumo = @(
        "Teste 1 - bitstream com ILA ($Top) - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
        "Programa: $App | commit $(git -C $Root rev-parse --short HEAD 2>$null)"
        "Clock: 100 MHz direto | ILA: profundidade $Prof, sondas em sondas.txt"
        "Pblock: $(Get-PblockXdc $Xdc) | fluxo: $Fluxo"
        "Timing: WNS $($v[0]) ns | TNS $($v[1]) ns | WHS $($v[4]) ns"
        "Recursos (core + ILA): $($util -join ' | ')"
        "Tempo do Vivado: $([math]::Round($sw.Elapsed.TotalMinutes, 1)) min"
        "Bitstream: $bitF"
        "Sondas:    $(Join-Path $Out "$Top.ltx")"
    )
    Set-Content -Path (Join-Path $Out 'resumo.txt') -Value $resumo -Encoding utf8
    $resumo | ForEach-Object { Write-Host $_ }
    if ([double]::Parse($v[0], [Globalization.CultureInfo]::InvariantCulture) -lt 0) {
        Write-Host 'AVISO: timing violado (WNS < 0): a ILA pode registrar valores errados' -ForegroundColor Yellow
    }
}

# ---- -Sim: referencia do xsim ------------------------------------------------------------
$SimDir = Join-Path $Out 'sim'
$RefCsv = Join-Path $SimDir 'xsim_ref.csv'
if ($Sim) {
    $appDir = Build-App
    New-Item -ItemType Directory -Force $SimDir | Out-Null
    Get-ChildItem $SimDir -Force | Remove-Item -Recurse -Force
    Copy-Item (Join-Path $appDir '*.mem') $SimDir
    $vlog = @('--sv', '--relax') + $Srcs + @(Join-Path $Root 'laboratorio\sim\tb_ila_ref.sv')
    Write-Host "xsim: tb_ila_ref, $Ciclos ciclos ($App) ..."
    if ((Invoke-Proc (Join-Path $VivadoBin 'xvlog.bat') $vlog $SimDir 'compile' 10) -ne 0 -or
        (Invoke-Proc (Join-Path $VivadoBin 'xelab.bat') @('--relax', 'tb_ila_ref', '-s', 'ila_ref') $SimDir 'elaborate' 10) -ne 0 -or
        (Invoke-Proc (Join-Path $VivadoBin 'xsim.bat') @('ila_ref', '-R', '-testplusarg', "CICLOS=$Ciclos") $SimDir 'simulate' 30) -ne 0) {
        Write-Host "xsim falhou (logs em $SimDir)" -ForegroundColor Red; exit 2
    }
    $log = Get-Content (Join-Path $SimDir 'simulate.txt')
    $log | Where-Object { $_ -match '^\[(PASS|FAIL)\]|^====' } | ForEach-Object { Write-Host $_ }
    if (-not ($log -match 'tb_ila_ref: 0 erro') -or -not (Test-Path $RefCsv)) { Write-Host 'Referencia invalida' -ForegroundColor Red; exit 2 }
    Write-Host "referencia: $RefCsv"
}

# ---- comparacao ILA x xsim ----------------------------------------------------------------
function Compare-Captura([string]$ilaCsv, [string]$relatorio) {
    $mapa = Join-Path $Out 'sondas.txt'; $ltx = Join-Path $Out "$Top.ltx"
    foreach ($f in $mapa, $ltx, $RefCsv) { if (-not (Test-Path $f)) { Write-Host "Falta $f (rodar -Bit e -Sim)" -ForegroundColor Red; exit 2 } }
    # sondas.txt: indice, nome do sinal no xsim_ref.csv, bit do sinal em cada bit da sonda.
    $sondas = @{}
    Get-Content $mapa | Where-Object { $_ -notmatch '^#' -and $_.Trim() } | ForEach-Object {
        $c = $_ -split '\s+'; $sondas[[int]$c[0]] = [pscustomobject]@{ Nome = $c[1]; Bits = @($c[2] -split ',' | ForEach-Object { [int]$_ }) } }
    # O Vivado divide uma sonda em varias colunas (uma por grupo de nets, ver o .ltx): cada grupo cobre os
    # bits leftIndex..rightIndex da sonda e o bit j do valor na coluna e o bit leftIndex+j da sonda.
    $grupos = @{}
    $j = Get-Content $ltx -Raw | ConvertFrom-Json
    foreach ($core in $j.ltx_root.ltx_data) { foreach ($c in @($core.debug_cores)) { foreach ($p in @($c.pins)) {
        if ($p.name -notmatch '^probe(\d+)$') { continue }
        foreach ($g in @($p.nets)) { $grupos[$g.name] = [pscustomobject]@{ Sonda = [int]$Matches[1]; Lo = [int]$p.leftIndex; Hi = [int]$p.rightIndex } }
    } } }
    $linhas = [IO.File]::ReadAllLines($ilaCsv)
    $cab = $linhas[0] -split ','
    $cTrig = [array]::IndexOf(@($cab | ForEach-Object { $_.Trim() }), 'TRIGGER')
    # Colunas: sinal do xsim e, para cada bit da coluna, o bit correspondente do sinal.
    $cols = @()
    for ($k = 0; $k -lt $cab.Count; $k++) {
        $b = $cab[$k].Trim() -replace '\[[\d:]+\]$', ''
        if (-not $grupos.ContainsKey($b)) { continue }
        $g = $grupos[$b]; $s = $sondas[$g.Sonda]
        $cols += [pscustomobject]@{ Col = $k; Nome = $s.Nome; Bits = @($g.Lo..$g.Hi | ForEach-Object { $s.Bits[$_] }) }
    }
    $cobertos = @($cols | ForEach-Object { $_.Bits.Count } | Measure-Object -Sum).Sum
    $total = @($sondas.Values | ForEach-Object { $_.Bits.Count } | Measure-Object -Sum).Sum
    if ($cTrig -lt 0 -or $cobertos -ne $total) {
        Write-Host "CSV da ILA nao bate com o .ltx (TRIGGER: $($cTrig -ge 0), bits achados $cobertos de $total)" -ForegroundColor Red; exit 2
    }
    $dados = @($linhas | Select-Object -Skip 1 | Where-Object { $_ -and $_ -notmatch '^Radix' })
    $trig = -1
    for ($r = 0; $r -lt $dados.Count; $r++) { if ((($dados[$r] -split ',')[$cTrig]).Trim() -eq '1') { $trig = $r; break } }
    if ($trig -lt 0) { Write-Host 'Sem linha com TRIGGER = 1 no CSV da ILA' -ForegroundColor Red; exit 2 }

    # Referencia: a partir da 1a linha com o gatilho (espera = 0 e, com -Pc, PC = valor).
    $ref = [IO.File]::ReadAllLines($RefCsv)
    $rc = $ref[0] -split ','
    $base = -1
    for ($r = 1; $r -lt $ref.Count; $r++) {
        $c = $ref[$r] -split ','
        if ($null -eq $PcVal -or [Convert]::ToUInt64($c[[array]::IndexOf($rc, 'pc')], 16) -eq $PcVal) { $base = $r; break }
    }
    if ($base -lt 0) { Write-Host "PC $Pc nao aparece nos $($ref.Count - 1) ciclos do xsim_ref.csv (aumentar -Ciclos no -Sim)" -ForegroundColor Red; exit 2 }

    $div = 0; $comp = 0; $rel = @(); $porSonda = @{}; $ignorados = 0
    $iPc = [array]::IndexOf($rc, 'pc'); $iIn = [array]::IndexOf($rc, 'instr')
    $iCol = @{}; for ($k = 0; $k -lt $rc.Count; $k++) { $iCol[$rc[$k]] = $k }
    for ($r = $trig; $r -lt $dados.Count; $r++) {
        $s = $base + ($r - $trig)
        if ($s -ge $ref.Count) { break }
        $a = $dados[$r] -split ','; $x = $ref[$s] -split ','
        foreach ($p in $cols) {
            # Digitos x/z do xsim (bytes da DMEM fora do data.mem, que na placa partem de 0): bits sem comparacao.
            $hx = $x[$iCol[$p.Nome]]
            $sig = [Convert]::ToUInt64(($hx -replace '[xXzZ]', '0'), 16)
            $conh = [Convert]::ToUInt64(($hx -replace '[0-9a-fA-F]', 'f' -replace '[xXzZ]', '0'), 16)
            $esp = [uint64]0; $msk = [uint64]0
            for ($q = 0; $q -lt $p.Bits.Count; $q++) {
                if (($sig -shr $p.Bits[$q]) -band 1) { $esp = $esp -bor ([uint64]1 -shl $q) }
                if (($conh -shr $p.Bits[$q]) -band 1) { $msk = $msk -bor ([uint64]1 -shl $q) }
            }
            if ($hx -match '[xXzZ]') { $ignorados++ }
            $lido = [Convert]::ToUInt64($a[$p.Col].Trim(), 16) -band $msk
            if ($lido -ne $esp) {
                $div++; $porSonda[$p.Nome] = 1 + [int]$porSonda[$p.Nome]
                if ($rel.Count -lt 30) { $rel += ('ciclo {0,6} (pc {1} instr {2}): {3,-7} ILA {4:x} xsim {5:x}' -f ($r - $trig), $x[$iPc], $x[$iIn], $p.Nome, $lido, $esp) }
            }
        }
        $comp++
    }
    $txt = @(
        "Comparacao ILA x xsim - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
        "ILA:  $ilaCsv ($($dados.Count) amostras, gatilho na amostra $trig)"
        "xsim: $RefCsv (gatilho no ciclo $($base - 1)$(if ($Pc) { ", PC = $Pc" }))"
        "Ciclos comparados: $comp | divergencias: $div$(if ($div) { ' (' + (($porSonda.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)" }) -join ', ') + ')' })"
        "Valores com x no xsim (bits nao comparados): $ignorados"
    ) + $rel
    Set-Content -Path $relatorio -Value $txt -Encoding utf8
    $txt | ForEach-Object { Write-Host $_ }
    Write-Host "relatorio: $relatorio"
    if ($div) { 1 } else { 0 }
}

if ($Comparar) {
    $rc = Compare-Captura $Comparar ([IO.Path]::ChangeExtension($Comparar, $null).TrimEnd('.') + '_comparacao.txt')
    exit $rc[-1]
}

# ---- -Capturar: grava, arma, espera o CPU_RESET, salva o CSV e compara -------------------
if ($Capturar) {
    $bitF = Join-Path $Out "$Top.bit"; $ltx = Join-Path $Out "$Top.ltx"; $mapa = Join-Path $Out 'sondas.txt'
    foreach ($f in $bitF, $ltx, $mapa) { if (-not (Test-Path $f)) { Write-Host "Falta $f (rodar -Bit)" -ForegroundColor Red; exit 2 } }
    $sondas = @(Get-Content $mapa | Where-Object { $_ -notmatch '^#' -and $_.Trim() } | ForEach-Object { $c = $_ -split '\s+'; [pscustomobject]@{ Idx = $c[0]; Nome = $c[1]; Bits = @($c[2] -split ',') } })
    $sEsp = $sondas | Where-Object Nome -eq 'espera'
    $gat = @("{ $($sEsp.Idx) 0 }")
    if ($Pc) {
        $sPc = $sondas | Where-Object Nome -eq 'pc'
        if ($PcVal % 4) { Write-Host '-Pc precisa ser multiplo de 4' -ForegroundColor Red; exit 2 }
        $bin = -join ($sPc.Bits.Count - 1 .. 0 | ForEach-Object { [string](($PcVal -shr [int]$sPc.Bits[$_]) -band 1) })
        $gat += "{ $($sPc.Idx) $bin }"
    }
    $capDir = Join-Path $Out 'capturas'
    New-Item -ItemType Directory -Force $capDir | Out-Null
    $csv = Join-Path $capDir "$Nome.csv"
    if (Test-Path $csv) { Remove-Item $csv -Force }
    $tcl = @"
open_hw_manager
connect_hw_server -allow_non_jtag
set alvos [get_hw_targets -quiet]
if {![llength `$alvos] || [catch {open_hw_target [lindex `$alvos 0]}]} { puts "ILA: SEM_PLACA"; exit 0 }
set dev [lindex [get_hw_devices -quiet xc7a100t*] 0]
if {`$dev eq ""} { puts "ILA: SEM_PLACA"; exit 0 }
current_hw_device `$dev
set_property PROGRAM.FILE {$(& $fwd $bitF)} `$dev
set_property PROBES.FILE {$(& $fwd $ltx)} `$dev
set_property FULL_PROBES.FILE {$(& $fwd $ltx)} `$dev
program_hw_devices `$dev
refresh_hw_device `$dev
set ila [lindex [get_hw_ilas -of_objects `$dev] 0]
# Gatilho na sonda n (bin = valor em binario, bit mais alto primeiro). O Vivado pode dividir a sonda em
# varios hw_probes (MAP probeN[hi:lo]): cada um recebe a sua fatia.
proc gatilho {n bin} {
    set w [string length `$bin]; set achou 0
    foreach p [get_hw_probes -of_objects `$::ila] {
        set m [get_property MAP `$p]
        if {[lindex [split `$m {[}] 0] ne "probe`$n"} { continue }
        set hi [expr {`$w - 1}]; set lo 0
        if {[regexp {\[(\d+)(?::(\d+))?\]} `$m -> hi lo] && `$lo eq ""} { set lo `$hi }
        set s [string range `$bin [expr {`$w - 1 - `$hi}] [expr {`$w - 1 - `$lo}]]
        set_property TRIGGER_COMPARE_VALUE "eq[string length `$s]'b`$s" `$p
        puts "ILA: gatilho `$p = `$s"; incr achou
    }
    if {!`$achou} { error "sonda probe`$n nao encontrada" }
}
foreach p [get_hw_probes -of_objects `$ila] { puts "ILA: sonda [get_property MAP `$p] = `$p" }
set_property CONTROL.DATA_DEPTH $Prof `$ila
set_property CONTROL.TRIGGER_POSITION $Posicao `$ila
set_property CONTROL.TRIGGER_MODE BASIC_ONLY `$ila
set_property CONTROL.TRIGGER_CONDITION AND `$ila
foreach g {$($gat -join ' ')} { lassign `$g n v; gatilho `$n `$v }
run_hw_ila `$ila
puts "ILA: ARMADA"
if {[catch {wait_on_hw_ila -timeout $EsperaMin `$ila}]} { puts "ILA: SEM_GATILHO"; exit 0 }
upload_hw_ila_data `$ila
write_hw_ila_data -csv_file -force {$(& $fwd $csv)} [current_hw_ila_data]
close_hw_target
disconnect_hw_server
puts "ILA: OK"
"@
    $hwDir = Join-Path $capDir "_$Nome"
    New-Item -ItemType Directory -Force $hwDir | Out-Null
    Set-Content -Path (Join-Path $hwDir 'captura.tcl') -Value $tcl -Encoding ascii
    Write-Host "Gravando a placa e armando a ILA (gatilho: espera = 0$(if ($Pc) { " e PC = $Pc" }), $Posicao amostras antes) ..."
    Write-Host 'Quando aparecer ARMADA: aperte e solte o CPU_RESET (chaves em 0, nada no PMOD JA).' -ForegroundColor Cyan
    $p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') -ArgumentList '-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', 'captura.tcl' `
        -WorkingDirectory $hwDir -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $hwDir 'stdout.txt') -RedirectStandardError (Join-Path $hwDir 'stderr.txt')
    $null = $p.Handle
    $vistas = 0; $lim = (Get-Date).AddMinutes($EsperaMin + 5)
    while (-not $p.HasExited -and (Get-Date) -lt $lim) {
        Start-Sleep -Milliseconds 500
        $ls = @(Get-Content (Join-Path $hwDir 'stdout.txt') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^ILA: ' })
        for (; $vistas -lt $ls.Count; $vistas++) {
            $l = $ls[$vistas]
            if ($l -match 'ARMADA') { Write-Host ">>> ILA ARMADA: aperte e solte o CPU_RESET agora (ate $EsperaMin min)" -ForegroundColor Green } else { Write-Host $l }
        }
    }
    if (-not $p.HasExited) { try { $p.Kill() } catch {}; Write-Host 'TIMEOUT' -ForegroundColor Red; exit 2 }
    $saida = Get-Content (Join-Path $hwDir 'stdout.txt') -ErrorAction SilentlyContinue
    for (; $vistas -lt @($saida | Where-Object { $_ -match '^ILA: ' }).Count; $vistas++) { Write-Host @($saida | Where-Object { $_ -match '^ILA: ' })[$vistas] }
    if ($saida -match 'ILA: SEM_PLACA') { Write-Host 'Placa nao encontrada (cabo USB e chave POWER)' -ForegroundColor Red; exit 3 }
    if ($saida -match 'ILA: SEM_GATILHO') { Write-Host "A ILA nao disparou em $EsperaMin min (o CPU_RESET foi apertado?)" -ForegroundColor Red; exit 4 }
    if (-not ($saida -match 'ILA: OK') -or -not (Test-Path $csv)) {
        Write-Host "Vivado falhou (log: $(Join-Path $hwDir 'vivado.log'))" -ForegroundColor Red
        Get-Content (Join-Path $hwDir 'vivado.log') -ErrorAction SilentlyContinue | Where-Object { $_ -match '^ERROR' } | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" }
        exit 2
    }
    Write-Host "captura: $csv"
    if (-not (Test-Path $RefCsv)) { Write-Host 'Sem xsim_ref.csv: rode -Sim e depois -Comparar' -ForegroundColor Yellow; exit 0 }
    $rc = Compare-Captura $csv (Join-Path $capDir "${Nome}_comparacao.txt")
    exit $rc[-1]
}
exit 0
