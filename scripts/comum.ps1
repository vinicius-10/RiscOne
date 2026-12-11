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

# Tamanho das memorias, so do processador.json: memorias.imem.palavras e memorias.dmem.palavras
# (palavras de 32 bits, inteiro > 0) e memorias.dmem.pilhaMinima (bytes livres exigidos para a pilha,
# inteiro >= 0). Sem o arquivo ou sem um dos campos o script para: nao ha valor padrao.
function Get-Memorias {
    $f = Join-Path $RaizRepo 'processador.json'
    $d = Get-Descritor
    if (-not $d) { Write-Error "processador.json nao encontrado: $f (tamanho das memorias em memorias.imem.palavras, memorias.dmem.palavras e memorias.dmem.pilhaMinima)" -ErrorAction Stop }
    $v = @{}
    foreach ($c in @(@('imem', 'palavras', 1), @('dmem', 'palavras', 1), @('dmem', 'pilhaMinima', 0))) {
        $x = $null
        if ($d.memorias -and $d.memorias.($c[0])) { $x = $d.memorias.($c[0]).($c[1]) }
        $campo = "memorias.$($c[0]).$($c[1])"
        if ($null -eq $x) { Write-Error "processador.json sem o campo $campo`: $f" -ErrorAction Stop }
        if (-not ($x -is [int] -or $x -is [long]) -or $x -lt $c[2]) {
            Write-Error "processador.json com valor invalido em $campo ($(ConvertTo-Json $x -Compress); precisa ser inteiro >= $($c[2])): $f" -ErrorAction Stop
        }
        $v[$campo] = [int]$x
    }
    [pscustomobject]@{ ImemPalavras = $v['memorias.imem.palavras']; DmemPalavras = $v['memorias.dmem.palavras']; PilhaMinima = $v['memorias.dmem.pilhaMinima'] }
}

# Confere o RTL com o processador.json, lendo o texto (sem compilar): INSTR_MEM_DEPTH e DATA_MEM_DEPTH
# do core.sv (padrao dos parametros, usado pelo top_core) e do tb_core.sv (localparams passadas ao
# core) iguais a memorias.imem.palavras e memorias.dmem.palavras. Cada um precisa aparecer uma vez
# so em cada arquivo, como "parameter int NOME = N" ou "localparam int NOME = N".
function Assert-MemoriasRtl($Mem) {
    $srcs = Get-PastaSrcs
    $difs = @()
    foreach ($f in @((Join-Path $srcs 'sources_1\new\core.sv'), (Join-Path $srcs 'sim_1\new\tb_core.sv'))) {
        if (-not (Test-Path -LiteralPath $f)) { Write-Error "Arquivo do RTL nao encontrado: $f" -ErrorAction Stop }
        $txt = [IO.File]::ReadAllText($f)
        foreach ($p in @(@('INSTR_MEM_DEPTH', 'imem', $Mem.ImemPalavras), @('DATA_MEM_DEPTH', 'dmem', $Mem.DmemPalavras))) {
            $ms = [regex]::Matches($txt, "(?m)^\s*(?:parameter|localparam)\s+int\s+$($p[0])\s*=\s*(\d+)")
            if ($ms.Count -ne 1) { Write-Error "$($p[0]) nao encontrado (ou repetido) em $f" -ErrorAction Stop }
            $n = [int]$ms[0].Groups[1].Value
            if ($n -ne $p[2]) { $difs += "$($p[0]) = $n em $(Split-Path -Leaf $f)" }
        }
    }
    if ($difs.Count) {
        Write-Error ("Tamanho das memorias no RTL diferente do processador.json (imem $($Mem.ImemPalavras), dmem $($Mem.DmemPalavras) palavras): " + ($difs -join ', ')) -ErrorAction Stop
    }
}

# Roda o software/build_sw.ps1 <App> num powershell filho, com stdout e stderr em $Log (UTF-16, como o
# "*>" que era usado antes), e devolve o codigo de saida. O stderr do filho nao pode virar
# NativeCommandError: com o $ErrorActionPreference = 'Stop' de quem chama, ele abortaria o script antes
# de conferir o codigo. Aqui o 'Continue' vale so dentro da funcao. RISCV_EXECUCAO_ANINHADA existe so
# durante a chamada (e herdada pelo filho): o build_sw aninhado nao cria registro de execucao proprio.
function Invoke-BuildSw([string]$App, [string]$Log) {
    $ErrorActionPreference = 'Continue'
    $sw = Join-Path $RaizRepo 'software\build_sw.ps1'
    $env:RISCV_EXECUCAO_ANINHADA = '1'
    try {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $sw $App 2>&1 |
            ForEach-Object { "$_" } | Out-File -FilePath $Log -Encoding unicode
    } finally { Remove-Item env:RISCV_EXECUCAO_ANINHADA -ErrorAction SilentlyContinue }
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

# ---- Registro de execucao: build/execucoes/<script>-<pid>.json (docs/CONTRATO_SCRIPTS.md) ----------
# A extensao do VS Code observa a pasta para mostrar os jobs rodando, inclusive os do terminal. Uso:
#   Start-Registro '<script>' $PSBoundParameters <vivado.log ou $null>
#   try { ...; Exit-Script <codigo> } finally { Stop-Registro }
# O registro nunca muda o console nem o codigo de saida: falha ao escrever e ignorada.

function Get-DataIso { (Get-Date).ToString("yyyy-MM-dd'T'HH:mm:sszzz", [Globalization.CultureInfo]::InvariantCulture) }

function Write-Registro {
    [IO.File]::WriteAllText($script:RegistroArquivo, (ConvertTo-Json $script:Registro), (New-Object Text.UTF8Encoding $false))
}

# Cria o registro (script, args, pid, inicio, log) e apaga os antigos: ficam os 20 mais recentes, e
# nunca o de um processo vivo. Os args sao os parametros recebidos, na forma -Nome valor.
function Start-Registro([string]$Script, $Bound, [string]$Log) {
    if ($env:RISCV_EXECUCAO_ANINHADA) { return }
    try {
        $dir = Join-Path $RaizRepo 'build\execucoes'
        New-Item -ItemType Directory -Force $dir | Out-Null
        $a = @(foreach ($k in $Bound.Keys) {
            $v = $Bound[$k]
            if ($v -is [switch]) { if ($v.IsPresent) { "-$k" } }
            else { "-$k"; foreach ($x in @($v)) { "$x" } }
        })
        $script:Registro = [ordered]@{
            script = $Script
            args   = $a
            pid    = $PID
            inicio = Get-DataIso
            log    = $(if ($Log) { [IO.Path]::GetFullPath($Log) } else { $null })
        }
        $script:RegistroArquivo = Join-Path $dir "$Script-$PID.json"
        Write-Registro
        Get-ChildItem $dir -Filter '*.json' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 20 |
            Where-Object { $_.BaseName -match '-(\d+)$' -and -not (Get-Process -Id $Matches[1] -ErrorAction SilentlyContinue) } |
            Remove-Item -Force -ErrorAction SilentlyContinue
    } catch { $script:RegistroArquivo = $null }
}

# Sai do script com $Codigo, guardando-o para o Stop-Registro (o finally nao ve o codigo do exit).
function Exit-Script([int]$Codigo) {
    $script:CodigoSaida = $Codigo
    exit $Codigo
}

# Grava fim e codigo (no finally do script). Sem Exit-Script o script parou por erro ou Ctrl+C: codigo 1.
function Stop-Registro {
    if (-not $script:RegistroArquivo) { return }
    try {
        $script:Registro.fim = Get-DataIso
        $script:Registro.codigo = $(if ($null -ne $script:CodigoSaida) { $script:CodigoSaida } else { 1 })
        Write-Registro
    } catch { }
}
