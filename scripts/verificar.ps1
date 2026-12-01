<#
.SYNOPSIS
  Confere se a infraestrutura local está pronta: saúde dos containers, schemas do
  PostgreSQL, Redis, filas e DLQs do RabbitMQ, buckets do MinIO e Mailpit.
.EXAMPLE
  .\scripts\verificar.ps1
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot '_comum.ps1')

Assert-Docker
if (-not (Test-Path $script:ArquivoEnv)) { throw 'compose/.env não existe. Rode .\scripts\subir.ps1 primeiro.' }
$cfg = Read-ArquivoEnv
$falhas = New-Object System.Collections.Generic.List[string]

function Test-Item {
    param([string] $Nome, [scriptblock] $Teste)
    try {
        $detalhe = & $Teste
        Write-Host ("[OK]    {0} {1}" -f $Nome, $detalhe) -ForegroundColor Green
    } catch {
        Write-Host ("[FALHA] {0}: {1}" -f $Nome, $_.Exception.Message) -ForegroundColor Red
        $falhas.Add($Nome)
    }
}

function Invoke-Docker {
    $ErrorActionPreference = 'Continue'
    $saida = & docker @args 2>&1
    if ($LASTEXITCODE -ne 0) { throw "docker $($args[0]) falhou: $saida" }
    return (($saida | Out-String).Trim())
}

foreach ($container in 'videonet-postgres', 'videonet-redis', 'videonet-rabbitmq', 'videonet-minio', 'videonet-mailpit') {
    Test-Item "container $container" {
        $estado = Invoke-Docker inspect -f '{{.State.Health.Status}}' $container
        if ($estado -ne 'healthy') { throw "estado '$estado'" }
        '(healthy)'
    }
}

Test-Item 'PostgreSQL: schemas por serviço' {
    $sql = "select string_agg(schema_name || ':' || schema_owner, ',' order by schema_name) from information_schema.schemata where schema_name in ('auth','video','processor')"
    $schemas = Invoke-Docker exec videonet-postgres psql -U $cfg.POSTGRES_USER -d $cfg.POSTGRES_DB -tAc $sql
    $esperado = 'auth:videonet_auth,processor:videonet_processor,video:videonet_video'
    if ($schemas -ne $esperado) { throw "encontrado '$schemas'" }
    "($schemas)"
}

Test-Item 'PostgreSQL: isolamento entre serviços' {
    $sql = "select has_schema_privilege('videonet_auth','video','USAGE') or has_schema_privilege('videonet_video','auth','USAGE') or has_schema_privilege('videonet_processor','video','USAGE')"
    $vazou = Invoke-Docker exec videonet-postgres psql -U $cfg.POSTGRES_USER -d $cfg.POSTGRES_DB -tAc $sql
    if ($vazou -ne 'f') { throw 'um serviço tem acesso ao schema de outro' }
    '(cada usuário só acessa o próprio schema)'
}

Test-Item 'Redis: PING' {
    $resposta = Invoke-Docker exec videonet-redis redis-cli ping
    if ($resposta -ne 'PONG') { throw "resposta '$resposta'" }
    '(PONG)'
}

Test-Item 'RabbitMQ: filas e DLQs' {
    $par = '{0}:{1}' -f $cfg.RABBITMQ_USER, $cfg.RABBITMQ_PASSWORD
    $cabecalho = @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($par)) }
    $url = 'http://127.0.0.1:{0}/api/queues/{1}' -f $cfg.RABBITMQ_PAINEL_PORTA, [uri]::EscapeDataString($cfg.RABBITMQ_VHOST)
    $filas = @(Invoke-RestMethod -Uri $url -Headers $cabecalho -UseBasicParsing | ForEach-Object { $_.name })
    $esperadas = 'video.processar', 'video.processar.dlq', 'video.eventos', 'video.eventos.dlq', 'video.notificacao', 'video.notificacao.dlq'
    $faltando = @($esperadas | Where-Object { $filas -notcontains $_ })
    if ($faltando.Count -gt 0) { throw "faltando: $($faltando -join ', ')" }
    "($($esperadas.Count) filas)"
}

Test-Item 'MinIO: buckets' {
    $lista = Invoke-Docker exec -e "APP_USER=$($cfg.MINIO_APP_ACCESS_KEY)" -e "APP_SENHA=$($cfg.MINIO_APP_SECRET_KEY)" videonet-minio sh -c 'mc alias set app http://localhost:9000 "$APP_USER" "$APP_SENHA" > /dev/null && mc ls app'
    foreach ($bucket in $cfg.MINIO_BUCKET_VIDEOS, $cfg.MINIO_BUCKET_ZIPS) {
        if ($lista -notmatch [regex]::Escape("$bucket/")) { throw "bucket '$bucket' não encontrado com o usuário da aplicação" }
    }
    "($($cfg.MINIO_BUCKET_VIDEOS), $($cfg.MINIO_BUCKET_ZIPS))"
}

Test-Item 'Mailpit: API' {
    $info = Invoke-RestMethod -Uri ('http://127.0.0.1:{0}/api/v1/info' -f $cfg.MAILPIT_WEB_PORTA) -UseBasicParsing
    "(versão $($info.Version), $($info.Messages) e-mails)"
}

Write-Host ''
if ($falhas.Count -gt 0) {
    Write-Host "$($falhas.Count) verificação(ões) falharam." -ForegroundColor Red
    exit 1
}
Write-Host 'Infraestrutura local OK.' -ForegroundColor Green
