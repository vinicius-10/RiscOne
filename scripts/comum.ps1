<#
.SYNOPSIS
    Funcoes comuns aos scripts do processador. Carregar com ". (Join-Path $PSScriptRoot 'comum.ps1')"
    (no software/build_sw.ps1, com o caminho de scripts/comum.ps1).
#>

# Raiz do repositorio (onde fica o processador.json).
$RaizRepo = Split-Path -Parent $PSScriptRoot

# Descritor processador.json (docs/CONTRATO_SCRIPTS.md), ou $null se ele nao existe. Tolera o BOM.
function Get-Descritor {
    $f = Join-Path $RaizRepo 'processador.json'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    try { [IO.File]::ReadAllText($f) | ConvertFrom-Json }
    catch { Write-Error "processador.json nao e um JSON valido: $f" -ErrorAction Stop }
}

# Caminho configuravel: variavel de ambiente $Var, senao pastas.<Campo> do processador.json, senao
# $Padrao. Aceita caminho absoluto ou relativo a raiz e devolve o absoluto; se ele nao existe, erro
# dizendo de onde o caminho veio.
function Get-Caminho([string]$Var, [string]$Campo, [string]$Padrao, [string]$Erro) {
    $v = [Environment]::GetEnvironmentVariable($Var)
    $origem = "variavel $Var"
    if (-not $v) {
        $d = Get-Descritor
        if ($d -and $d.pastas) { $v = $d.pastas.$Campo }
        $origem = "processador.json, pastas.$Campo"
    }
    if (-not $v) { $v = $Padrao; $origem = 'caminho padrao' }
    if (-not [IO.Path]::IsPathRooted($v)) { $v = Join-Path $RaizRepo $v }
    $v = [IO.Path]::GetFullPath($v)
    if (-not (Test-Path -LiteralPath $v)) { Write-Error "$Erro`: $v (de $origem)" -ErrorAction Stop }
    $v
}

# Projeto do Vivado (.xpr) e as pastas <nome>.srcs e <nome>.runs ao lado dele.
function Get-ProjetoVivado { Get-Caminho 'RISCV_PROJETO_VIVADO' 'projetoVivado' 'vivado\processador_riscV.xpr' 'Projeto do Vivado nao encontrado' }
function Get-PastaSrcs { [IO.Path]::ChangeExtension((Get-ProjetoVivado), 'srcs') }
function Get-PastaRuns { [IO.Path]::ChangeExtension((Get-ProjetoVivado), 'runs') }
# Pasta dos programas (software/apps).
function Get-PastaApps { Get-Caminho 'RISCV_PASTA_APPS' 'apps' 'software\apps' 'Pasta de apps nao encontrada' }

# Roda o software/build_sw.ps1 <App> num powershell filho, com stdout e stderr em $Log (UTF-16, como o
# "*>" que era usado antes), e devolve o codigo de saida. O stderr do filho nao pode virar
# NativeCommandError: com o $ErrorActionPreference = 'Stop' de quem chama, ele abortaria o script antes
# de conferir o codigo. Aqui o 'Continue' vale so dentro da funcao.
function Invoke-BuildSw([string]$App, [string]$Log) {
    $ErrorActionPreference = 'Continue'
    $sw = Join-Path $RaizRepo 'software\build_sw.ps1'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $sw $App 2>&1 |
        ForEach-Object { "$_" } | Out-File -FilePath $Log -Encoding unicode
    return $LASTEXITCODE
}

# Linhas que explicam a falha do build_sw, tiradas do $Log: os erros do gcc e do ligador e a mensagem
# do Write-Error, que o PowerShell quebra em 120 colunas (juntada de volta numa linha so).
function Get-BuildSwErro([string]$Log) {
    $ls = @(Get-Content $Log -ErrorAction SilentlyContinue)
    $erros = @($ls | Where-Object { $_ -match ': (fatal )?error:|will not fit in region' })
    $pos = @(0..($ls.Count - 1) | Where-Object { $ls[$_] -match '^(No|At) .+:\d+ (caractere|char):\d+' })
    if ($pos.Count) {
        $ini = $pos[0] - 1
        while ($ini -ge 0 -and $ls[$ini] -notmatch ' : ') { $ini-- }
        if ($ini -ge 0) { $erros += ($ls[$ini..($pos[0] - 1)] -join '') -replace '^.*?\.ps1 : |^\w+ : ', '' }
    }
    $erros | Select-Object -First 15
}
