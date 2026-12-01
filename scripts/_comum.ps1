# Funções compartilhadas pelos scripts (compatível com Windows PowerShell 5.1 e PowerShell 7).
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Raiz = Split-Path -Parent $PSScriptRoot
$script:PastaCompose = Join-Path $script:Raiz 'compose'
$script:ArquivoCompose = Join-Path $script:PastaCompose 'docker-compose.yml'
$script:ArquivoEnv = Join-Path $script:PastaCompose '.env'
$script:ArquivoEnvExemplo = Join-Path $script:PastaCompose '.env.example'

# Função simples (sem [Parameter]) para que argumentos como -d cheguem intactos ao docker.
function Invoke-Compose {
    & docker compose --project-directory $script:PastaCompose -f $script:ArquivoCompose --env-file $script:ArquivoEnv @args
    if ($LASTEXITCODE -ne 0) { throw "docker compose $($args -join ' ') falhou (código $LASTEXITCODE)." }
}

function Assert-Docker {
    # No Windows PowerShell 5.1, stderr redirecionado de um comando nativo vira erro com 'Stop'.
    $ErrorActionPreference = 'Continue'
    & docker info --format '{{.ServerVersion}}' *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Docker não está em execução. Abra o Docker Desktop e tente de novo.' }
}

function Initialize-ArquivoEnv {
    if (-not (Test-Path $script:ArquivoEnv)) {
        Copy-Item $script:ArquivoEnvExemplo $script:ArquivoEnv
        Write-Host "Criado compose/.env a partir de compose/.env.example."
    }
}

function Read-ArquivoEnv {
    $valores = @{}
    foreach ($linha in Get-Content $script:ArquivoEnv) {
        $texto = $linha.Trim()
        if ($texto -eq '' -or $texto.StartsWith('#') -or -not $texto.Contains('=')) { continue }
        $partes = $texto.Split('=', 2)
        $chave = $partes[0].Trim()
        $valor = $partes[1].Trim()
        if ($valor -match '^(["''])(.*)\1(\s+#.*)?$') {
            $valor = $Matches[2]
        } else {
            $valor = ($valor -replace ' +#.*$', '').TrimEnd()
        }
        # Como no Compose, variáveis do ambiente têm prioridade sobre o .env.
        $doAmbiente = [Environment]::GetEnvironmentVariable($chave)
        if (-not [string]::IsNullOrEmpty($doAmbiente)) { $valor = $doAmbiente }
        $valores[$chave] = $valor
    }
    return $valores
}
