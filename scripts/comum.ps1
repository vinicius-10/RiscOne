<#
.SYNOPSIS
    Funcoes comuns aos scripts do processador. Carregar com ". (Join-Path $PSScriptRoot 'comum.ps1')".
#>

# Roda o software/build_sw.ps1 <App> num powershell filho, com stdout e stderr em $Log (UTF-16, como o
# "*>" que era usado antes), e devolve o codigo de saida. O stderr do filho nao pode virar
# NativeCommandError: com o $ErrorActionPreference = 'Stop' de quem chama, ele abortaria o script antes
# de conferir o codigo. Aqui o 'Continue' vale so dentro da funcao.
function Invoke-BuildSw([string]$App, [string]$Log) {
    $ErrorActionPreference = 'Continue'
    $sw = Join-Path (Split-Path -Parent $PSScriptRoot) 'software\build_sw.ps1'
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
