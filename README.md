# videonet-database-infra

Infraestrutura de dados local da solução VideoNet: PostgreSQL, Redis, RabbitMQ, MinIO e Mailpit, com os scripts de criação do banco, filas e buckets. Faz parte da solução **VideoNet** (Hackathon Fase 5 - SOAT/FIAP).

Tudo roda na máquina local com Docker; não há provisionamento em nuvem. Cada componente local tem um equivalente gerenciado documentado para uma futura implantação na AWS.

## O que este repositório entrega

- PostgreSQL 16 com um schema e um usuário por serviço.
- Redis 7 para o cache da listagem de status.
- RabbitMQ com management UI, filas `video.processar`, `video.eventos` e `video.notificacao`, retry e DLQ.
- MinIO (S3 local) com os buckets de vídeos e de ZIPs.
- Mailpit (SMTP falso) para visualizar o e-mail de erro em http://localhost:8025.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `compose/` | Docker Compose dos serviços de dados e mensageria |
| `scripts/` | Scripts PowerShell para subir, derrubar e verificar a infraestrutura |
| `sql/` | Script de criação do banco (schemas e usuários por serviço) |
| `rabbitmq/` | Definições de exchanges, filas, retry e DLQ |
| `docs/` | Documentação e diagramas |

## Repositórios da solução

| Repositório | Papel |
|---|---|
| [videonet-auth-service](https://github.com/tiagomiele/videonet-auth-service) | Cadastro, login (JWT) e notificação de erro por e-mail |
| [videonet-video-service](https://github.com/tiagomiele/videonet-video-service) | API de vídeos, status e orquestração da Saga |
| [videonet-processor-service](https://github.com/tiagomiele/videonet-processor-service) | Extração de frames com ffmpeg e geração do ZIP |
| [videonet-database-infra](https://github.com/tiagomiele/videonet-database-infra) | PostgreSQL, Redis, RabbitMQ, MinIO e Mailpit locais |
| [videonet-kubernetes-infra](https://github.com/tiagomiele/videonet-kubernetes-infra) | Stack completa, observabilidade e manifests Kubernetes |

## CI

Todo push e PR executa: actionlint, validação dos arquivos Docker Compose (`docker compose config`), PSScriptAnalyzer nos scripts PowerShell, Trivy (configuração) e Gitleaks.

## Fluxo de branches

`feature` → PR para `homolog` → PR de `homolog` para `main`.
