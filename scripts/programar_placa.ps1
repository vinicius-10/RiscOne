<#
.SYNOPSIS
    Grava um bitstream na Nexys A7 (JTAG pelo USB) sem abrir a GUI do Vivado.

.EXAMPLE
    .\scripts\programar_placa.ps1 -Detect                 # so confere se a placa esta conectada
    .\scripts\programar_placa.ps1 -Detect -Rapido         # idem pelo USB do Windows, sem abrir o Vivado (~1,5 s)
    .\scripts\programar_placa.ps1 leds                    # build/programa/leds/top_core.bit (trocar_programa.ps1)
    .\scripts\programar_placa.ps1 -Run impl_3             # bitstream gerado na GUI para a implementacao impl_3
    .\scripts\programar_placa.ps1 -Base base              # build/synth/base/top_core.bit (synth.ps1 -Bitstream)
    .\scripts\programar_placa.ps1 -Bit D:\caminho\x.bit   # qualquer .bit

.NOTES
    Fluxo tipico: trocar_programa.ps1 <app> -Base <tag> (ou -Run impl_N) e depois programar_placa.ps1 <app>.
    Grava so o FPGA (volatil): ao desligar a placa volta o que estiver na flash.
    Usa scripts/programar_placa.tcl. Saida em build/placa/ (ignorado pelo git): vivado.log, stdout.txt.
    Codigo de saida: 0 se gravou (ou, com -Detect, se a placa foi encontrada), 2 se o Vivado falhou,
    3 se nenhuma placa foi encontrada.
    -Detect -Rapido so ve o adaptador USB-JTAG da Digilent (nao abre o JTAG nem confere o FPGA) e nao
    escreve nada em build/placa/.
#>
param(
    [Parameter(Position = 0)]
    [string]$App,                 # build/programa/<App>/top_core.bit
    [string]$Bit,                 # ou: caminho de um .bit
    [string]$Run,                 # ou: <projeto do Vivado>.runs/<Run>/top_core.bit (GUI)
    [string]$Base,                # ou: build/synth/<Base>/top_core.bit (synth.ps1 -Tag <Base> -Bitstream)
    [switch]$Detect,              # so detecta a placa, sem gravar
    [switch]$Rapido,              # com -Detect: procura o adaptador USB-JTAG no Windows, sem abrir o Vivado
    [switch]$Preparar,            # abre o Vivado e a placa antes do bitstream e espera o pedido de gravacao (-Preparado)
    [switch]$Preparado,           # pede ao preparo (-Preparar) que grave o .bit de -App/-Bit/-Run/-Base
    [int]$TimeoutMin = 5,
    [string]$VivadoBin = $(if ($env:VIVADO_BIN) { $env:VIVADO_BIN } else { 'D:\ProgramFiles\AMDVitis\2025.2\Vivado\bin' })
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum.ps1')
$Root = Split-Path -Parent $PSScriptRoot
$Out  = Join-Path $Root 'build\placa'
$Prep = Join-Path $Out 'preparo'   # sinais do preparo: pronto.txt (placa aberta) e gravar.txt (o bit a gravar)
$Tcl  = Join-Path $PSScriptRoot 'programar_placa.tcl'

if ($Rapido) {
    if (-not $Detect) { Write-Error 'Use -Rapido junto com -Detect' }
    # Adaptador USB-JTAG da Nexys A7: FTDI FT2232H (dispositivo composto USB\VID_0403&PID_6010\<serie>) que
    # se apresenta ao barramento como "Digilent USB Device" (EEPROM gravada pela Digilent; um FT2232H
    # qualquer se apresenta com outro nome). Consulta pelo CIM: nao precisa de administrador.
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $motivo = 'nenhum adaptador USB-JTAG da Digilent conectado (USB\VID_0403&PID_6010)'
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -Filter "DeviceID LIKE 'USB\\VID_0403&PID_6010\\%'")) {
        $p = Invoke-CimMethod -InputObject $d -MethodName GetDeviceProperties `
            -Arguments @{ devicePropertyKeys = @('DEVPKEY_Device_BusReportedDeviceDesc') }
        $desc = $p.deviceProperties[0].Data
        if ($desc -notmatch 'Digilent') { continue }
        if ($d.Status -ne 'OK') { $motivo = "adaptador $($d.DeviceID) ($desc) com status $($d.Status)"; continue }
        Write-Host "adaptador $($d.DeviceID) ($desc)"
        Write-Host ("placa encontrada ({0:N1} s)" -f $sw.Elapsed.TotalSeconds) -ForegroundColor Green
        exit 0
    }
    Write-Host "SEM_PLACA $motivo"
    Write-Host 'Placa nao encontrada.' -ForegroundColor Red; exit 3
}

Start-Registro 'programar_placa' $PSBoundParameters (Join-Path $Out 'vivado.log')
try {   # ate o fim do script; o finally fecha o registro de execucao (build/execucoes)

if ($Preparar -and ($Detect -or $Preparado -or $App -or $Bit -or $Run -or $Base)) {
    Write-Error '-Preparar nao leva bitstream, -Detect nem -Preparado'
}
if (-not $Detect -and -not $Preparar) {
    $n = @($App, $Bit, $Run, $Base | Where-Object { $_ }).Count
    if ($n -ne 1) { Write-Error 'Informe o bitstream: <app>, -Bit <arquivo.bit>, -Run <impl_N> ou -Base <tag> (so um), ou use -Detect' }
    if ($App) { $Bit = Join-Path $Root "build\programa\$App\top_core.bit" }
    if ($Run) { $Bit = Join-Path (Get-PastaRuns) "$Run\top_core.bit" }
    if ($Base) { $Bit = Join-Path $Root "build\synth\$Base\top_core.bit" }
    if (-not (Test-Path $Bit)) {
        Write-Error "Bitstream nao encontrado: $Bit$(if ($Base) { " (rode synth.ps1 -Tag $Base -Bitstream)" })"
    }
    $Bit = (Resolve-Path $Bit).Path
    $info = Get-Item $Bit
    Write-Host ("bitstream: {0} ({1:yyyy-MM-dd HH:mm})" -f $Bit, $info.LastWriteTime)
    # Sondas de debug (ILA, VIO...): o .ltx de mesmo nome ao lado do .bit (o Vivado grava os dois). Sem ele, a
    # gravacao segue como antes. Serve a qualquer debug core: o .ltx ja lista os cores que o bitstream tem.
    $Ltx = [IO.Path]::ChangeExtension($Bit, '.ltx')
    if (Test-Path $Ltx) { Write-Host "sondas: $((Resolve-Path $Ltx).Path)" } else { $Ltx = $null }
}
if ($Preparado) {
    # Pedido ao preparo: o bit (e o .ltx, se houver) vai para gravar.txt, escrito inteiro e depois renomeado.
    # O preparo (-Preparar) grava e sai. Sem preparo esperando, erro: quem chama grava pelo caminho normal.
    if (-not (Test-Path (Join-Path $Prep 'pronto.txt'))) { Write-Error 'Nenhum preparo esperando a gravacao: rode programar_placa.ps1 -Preparar antes' }
    $pedido = Join-Path $Prep 'gravar.tmp'
    $conteudo = @($Bit); if ($Ltx) { $conteudo += $Ltx }
    Set-Content -Path $pedido -Value $conteudo -Encoding ascii
    Move-Item -Force $pedido (Join-Path $Prep 'gravar.txt')
    Write-Host "gravacao pedida ao preparo: $Bit"
    Exit-Script 0
}

New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Force | Remove-Item -Recurse -Force
New-Item -ItemType Directory -Force $Prep | Out-Null

$modo = if ($Detect) { 'detect' } elseif ($Preparar) { 'preparar' } else { 'program' }
$tclArgs = @('-mode', 'batch', '-nojournal', '-log', 'vivado.log', '-source', ($Tcl -replace '\\', '/'), '-tclargs', $modo)
if ($Preparar) {
    $tclArgs += ($Prep -replace '\\', '/')
} elseif (-not $Detect) {
    $tclArgs += ($Bit -replace '\\', '/')
    if ($Ltx) { $tclArgs += ($Ltx -replace '\\', '/') }   # so passa o argumento se existir (o .tcl le ltx vazio)
}
$quoted = $tclArgs | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }

$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath (Join-Path $VivadoBin 'vivado.bat') -ArgumentList $quoted `
    -WorkingDirectory $Out -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $Out 'stdout.txt') -RedirectStandardError (Join-Path $Out 'stderr.txt')
$null = $p.Handle  # sem isso o PowerShell 5.1 perde o ExitCode
$limite = (Get-Date).AddMinutes($TimeoutMin); $avisou = $false
while (-not $p.WaitForExit(500)) {
    if ($Preparar -and -not $avisou -and (Test-Path (Join-Path $Prep 'pronto.txt'))) {
        Write-Host 'placa preparada: aguardando o bitstream'; $avisou = $true
    }
    if ((Get-Date) -gt $limite) {
        try { $p.Kill() } catch {}
        Write-Host "TIMEOUT apos $TimeoutMin min" -ForegroundColor Red; Exit-Script 2
    }
}
$sw.Stop()

$log = Get-Content (Join-Path $Out 'vivado.log') -ErrorAction SilentlyContinue
$log | Where-Object { $_ -match '^PLACA:' } | ForEach-Object { Write-Host ($_ -replace '^PLACA:\s*', '') }
if ($log -match '^PLACA: SEM_PLACA') {
    Write-Host 'Placa nao encontrada.' -ForegroundColor Red; Exit-Script 3
}
if ($p.ExitCode -ne 0 -or -not ($log -match '^PLACA: OK')) {
    Write-Host "Vivado falhou (codigo $($p.ExitCode)). Erros:" -ForegroundColor Red
    $log | Where-Object { $_ -match '^ERROR|^CRITICAL' } | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" }
    $log | Select-Object -Last 8 | ForEach-Object { Write-Host "  | $_" }
    Write-Host "  log: $(Join-Path $Out 'vivado.log')"
    Exit-Script 2
}
$acao = if ($Detect) { 'placa encontrada' } else { 'placa gravada' }
Write-Host ("{0} ({1:N1} s)" -f $acao, $sw.Elapsed.TotalSeconds) -ForegroundColor Green
Exit-Script 0
} finally { Stop-Registro }
