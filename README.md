# videonet-database-infra

Infraestrutura de dados local da solução VideoNet: PostgreSQL, Redis, RabbitMQ, MinIO e Mailpit, com os scripts de criação do banco, filas e buckets. Faz parte da solução **VideoNet** (Hackathon Fase 5 - SOAT/FIAP).

> **Documentação central da solução:** [README do videonet-video-service](https://github.com/tiagomiele/videonet-video-service#readme) (arquitetura, Saga, execução e AWS futura) e [requisitos com evidências](https://github.com/tiagomiele/videonet-video-service/blob/main/README-requisitos-obrigatorios-fase5.md).

Tudo roda na máquina local com Docker; não há provisionamento em nuvem. Cada componente local tem um equivalente gerenciado documentado para uma futura implantação na AWS.

## O que este repositório entrega

| Componente | Imagem | Porta no host (127.0.0.1) | Para quê |
|---|---|---|---|
| PostgreSQL | `postgres:16.16-alpine` | 5432 | Banco `videonet` com um schema e um usuário por serviço |
| Redis | `redis:7.4.12-alpine` | 6379 | Cache da listagem de status |
| RabbitMQ | `rabbitmq:4.2.9-management-alpine` | 5672 (AMQP), 15672 (painel) | Comandos e eventos da Saga, com DLQ |
| MinIO | `pgsty/minio:RELEASE.2026-08-04T00-00-00Z` | 9000 (S3), 9001 (console) | Buckets dos vídeos e dos ZIPs |
| Mailpit | `axllent/mailpit:v1.34.1` | 1025 (SMTP), 8025 (caixa de entrada) | E-mail de erro para o usuário |

Os containers `rabbitmq-init` e `minio-init` rodam uma vez para criar filas, buckets e o usuário S3 da aplicação. Todos usam a rede Docker `videonet`, a mesma que a stack completa (`videonet-kubernetes-infra`) usa.

> A MinIO deixou de publicar a imagem `minio/minio` no Docker Hub. `pgsty/minio` é um fork comunitário do mesmo código, com a mesma API S3.

## Como usar (Windows PowerShell)

Pré-requisito: Docker Desktop em execução.

```powershell
.\scripts\subir.ps1        # cria compose\.env (se não existir), sobe tudo e espera ficar saudável
.\scripts\verificar.ps1    # confere containers, schemas, filas, buckets e Mailpit
.\scripts\derrubar.ps1     # para os containers e mantém os dados
.\scripts\derrubar.ps1 -Limpar   # para e apaga os volumes
```

Se o Windows bloquear os scripts: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force` (vale só para a janela atual).

As credenciais ficam em `compose/.env`, gerado a partir de `compose/.env.example`. São só para o ambiente local; o `.env` não vai para o Git.

## Banco de dados

| Schema | Usuário | Serviço |
|---|---|---|
| `auth` | `videonet_auth` | Auth Service |
| `video` | `videonet_video` | Video Service |
| `processor` | `videonet_processor` | Processor Service (idempotência) |

Cada usuário é dono do seu schema (com `search_path` apontando para ele) e não tem acesso aos outros. As tabelas são criadas pelo Flyway de cada serviço. O script fica em `sql/01-schemas.sql` e roda só na primeira subida (volume vazio).

## Mensageria (vhost `videonet`)

| Exchange | Routing key / fila | Produtor → consumidor | DLQ |
|---|---|---|---|
| `videonet.comandos` | `video.processar` | Video → Processor | `video.processar.dlq` |
| `videonet.eventos` | `video.eventos` | Processor → Video | `video.eventos.dlq` |
| `videonet.notificacoes` | `video.notificacao` | Video → Auth | `video.notificacao.dlq` |

Filas e mensagens são duráveis. O consumidor tenta 3 vezes com espera crescente (Spring AMQP); depois rejeita a mensagem, e a exchange `videonet.dlx` a encaminha para a DLQ. As definições ficam em `rabbitmq/definitions.json`, e o contrato das mensagens está no `videonet-video-service` (`docs/arquitetura/contrato-mensagens.md`).

## Armazenamento (MinIO)

- Buckets `videonet-videos` (upload) e `videonet-zips` (resultado).
- Usuário da aplicação `videonet-app` com política `readwrite`; o usuário root serve só para o console.

## Pronto para a AWS

O ambiente atual é local. Cada componente tem um equivalente gerenciado, e os serviços trocam só o adaptador e a configuração:

| Local | AWS |
|---|---|
| PostgreSQL | Amazon RDS for PostgreSQL |
| Redis | Amazon ElastiCache for Redis |
| RabbitMQ | Amazon SQS com DLQ (ou Amazon MQ for RabbitMQ) |
| MinIO | Amazon S3 |
| Mailpit | Amazon SES |

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `compose/` | `docker-compose.yml` e `.env.example` |
| `scripts/` | `subir.ps1`, `verificar.ps1`, `derrubar.ps1` |
| `sql/` | Criação dos schemas e usuários por serviço |
| `rabbitmq/` | Exchanges, filas e DLQs |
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

Todo push e PR executa: actionlint, validação do Docker Compose (`docker compose config`), PSScriptAnalyzer nos scripts PowerShell, **smoke test** (sobe a stack, roda `verificar.ps1` e derruba), Trivy (configuração) e Gitleaks.

## Fluxo de branches

`feature` → PR para `homolog` → PR de `homolog` para `main`.
