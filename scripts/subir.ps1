<#
.SYNOPSIS
  Sobe PostgreSQL, Redis, RabbitMQ, MinIO e Mailpit e espera todos ficarem saudáveis.
.EXAMPLE
  .\scripts\subir.ps1
#>
[CmdletBinding()]
param(
    [int] $TempoLimiteSegundos = 240
)
. (Join-Path $PSScriptRoot '_comum.ps1')

Assert-Docker
Initialize-ArquivoEnv

Write-Host 'Subindo a infraestrutura local do VideoNet...'
Invoke-Compose up -d --wait --wait-timeout $TempoLimiteSegundos postgres redis rabbitmq minio mailpit
Write-Host 'Criando exchanges, filas e DLQs no RabbitMQ...'
Invoke-Compose run --rm rabbitmq-init
Write-Host 'Criando buckets e usuário da aplicação no MinIO...'
Invoke-Compose run --rm minio-init

$cfg = Read-ArquivoEnv
Write-Host ''
Write-Host 'Infraestrutura pronta:' -ForegroundColor Green
@(
    [pscustomobject]@{ Servico = 'PostgreSQL';        Endereco = "localhost:$($cfg.POSTGRES_PORTA) (banco $($cfg.POSTGRES_DB))" }
    [pscustomobject]@{ Servico = 'Redis';             Endereco = "localhost:$($cfg.REDIS_PORTA)" }
    [pscustomobject]@{ Servico = 'RabbitMQ (AMQP)';   Endereco = "localhost:$($cfg.RABBITMQ_PORTA) (vhost $($cfg.RABBITMQ_VHOST))" }
    [pscustomobject]@{ Servico = 'RabbitMQ (painel)'; Endereco = "http://localhost:$($cfg.RABBITMQ_PAINEL_PORTA)" }
    [pscustomobject]@{ Servico = 'MinIO (S3)';        Endereco = "http://localhost:$($cfg.MINIO_PORTA)" }
    [pscustomobject]@{ Servico = 'MinIO (console)';   Endereco = "http://localhost:$($cfg.MINIO_CONSOLE_PORTA)" }
    [pscustomobject]@{ Servico = 'Mailpit (SMTP)';    Endereco = "localhost:$($cfg.MAILPIT_SMTP_PORTA)" }
    [pscustomobject]@{ Servico = 'Mailpit (caixa)';   Endereco = "http://localhost:$($cfg.MAILPIT_WEB_PORTA)" }
) | Format-Table -AutoSize
Write-Host 'Credenciais locais: compose/.env. Para conferir tudo: .\scripts\verificar.ps1'
