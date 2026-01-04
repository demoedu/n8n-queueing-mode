# n8n Railway Queue Mode

n8n을 Queue Mode로 배포하기 위한 설정입니다.

## Architecture

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  n8n-main   │────▶│    Redis    │◀────│  n8n-worker │
│  (UI/API)   │     │   (Queue)   │     │ (Execution) │
└──────┬──────┘     └─────────────┘     └──────┬──────┘
       │                                        │
       └──────────────────┬─────────────────────┘
                          ▼
                  ┌─────────────┐
                  │  PostgreSQL │
                  └─────────────┘
```

## Included Tools

| Tool      | Version | Purpose           |
| --------- | ------- | ----------------- |
| ffmpeg    | latest  | Video editing     |
| yt-dlp    | latest  | YouTube download  |
| chromium  | latest  | Browser           |
| puppeteer | latest  | Web scraping      |
| deno      | latest  | Deno runtime      |
| python3   | 3.x     | yt-dlp dependency |

## Local Development

```bash
# 1. Copy environment file
cp .env.example .env

# 2. Generate encryption key
echo "N8N_ENCRYPTION_KEY=$(openssl rand -hex 32)" >> .env

# 3. Start services
docker compose up -d

# 4. Access n8n
open http://localhost:5678
```

## Configuration (.env)

### Required
| Variable             | Description                            |
| -------------------- | -------------------------------------- |
| `N8N_ENCRYPTION_KEY` | Encryption key (same for all services) |

### Database
| Variable      | Default  | Description       |
| ------------- | -------- | ----------------- |
| `DB_HOST`     | postgres | PostgreSQL host   |
| `DB_PORT`     | 5432     | PostgreSQL port   |
| `DB_NAME`     | n8n      | Database name     |
| `DB_USER`     | n8n      | Database user     |
| `DB_PASSWORD` | n8n      | Database password |

### Redis
| Variable         | Default | Description    |
| ---------------- | ------- | -------------- |
| `REDIS_HOST`     | redis   | Redis host     |
| `REDIS_PORT`     | 6379    | Redis port     |
| `REDIS_PASSWORD` | (empty) | Redis password |

### URLs
| Variable      | Default               | Description      |
| ------------- | --------------------- | ---------------- |
| `N8N_HOST`    | localhost             | n8n hostname     |
| `N8N_PORT`    | 5678                  | n8n port         |
| `WEBHOOK_URL` | http://localhost:5678 | Webhook base URL |

### Worker
| Variable                | Default | Description                      |
| ----------------------- | ------- | -------------------------------- |
| `WORKER_REPLICAS`       | 1       | Number of workers                |
| `N8N_CONCURRENCY_LIMIT` | 10      | Concurrent executions per worker |

### Performance
| Variable                  | Default | Description                         |
| ------------------------- | ------- | ----------------------------------- |
| `NODE_MAX_MEMORY`         | 4096    | Max memory (MB)                     |
| `EXECUTIONS_DATA_MAX_AGE` | 168     | Prune executions older than (hours) |

### Nodes
| Variable        | Default | Description                        |
| --------------- | ------- | ---------------------------------- |
| `NODES_EXCLUDE` | []      | Nodes to exclude ([] = enable all) |

## Railway Deployment

### Step 1: 프로젝트 생성

```bash
cd n8n-railway
railway login
railway init
```

### Step 2: PostgreSQL & Redis 추가

Railway 대시보드에서:
1. **+ New** → **Database** → **PostgreSQL**
2. **+ New** → **Database** → **Redis**

### Step 3: Main 서비스 배포

```bash
# GitHub 연결 또는 직접 배포
railway up
```

Railway가 `railway.json`을 읽어 자동으로 Dockerfile 빌드

### Step 4: Worker 서비스 추가

Railway 대시보드에서:
1. **+ New** → **Empty Service**
2. **Settings** → **Source** → 같은 GitHub repo 연결
3. **Settings** → **Build** → **Dockerfile Path**: `Dockerfile.worker`
4. **Settings** → **Deploy** → **Start Command**: `n8n worker`

### Step 5: 환경변수 설정

**Shared Variables (Variables 탭에서 생성):**

```bash
# 암호화 키 생성
openssl rand -hex 32
```

**Main 서비스 (n8n-main):**
```
N8N_ENCRYPTION_KEY=<생성한 키>
EXECUTIONS_MODE=queue
QUEUE_HEALTH_CHECK_ACTIVE=true
OFFLOAD_MANUAL_EXECUTIONS_TO_WORKERS=true

# URLs
N8N_HOST=0.0.0.0
N8N_PORT=5678
N8N_PROTOCOL=https
WEBHOOK_URL=https://${{RAILWAY_PUBLIC_DOMAIN}}
N8N_EDITOR_BASE_URL=https://${{RAILWAY_PUBLIC_DOMAIN}}

# Database (Postgres 서비스 참조)
DB_TYPE=postgresdb
DB_POSTGRESDB_HOST=${{Postgres.PGHOST}}
DB_POSTGRESDB_PORT=${{Postgres.PGPORT}}
DB_POSTGRESDB_DATABASE=${{Postgres.PGDATABASE}}
DB_POSTGRESDB_USER=${{Postgres.PGUSER}}
DB_POSTGRESDB_PASSWORD=${{Postgres.PGPASSWORD}}

# Redis (Redis 서비스 참조)
QUEUE_BULL_REDIS_HOST=${{Redis.REDISHOST}}
QUEUE_BULL_REDIS_PORT=${{Redis.REDISPORT}}
QUEUE_BULL_REDIS_PASSWORD=${{Redis.REDISPASSWORD}}

# Workers & Performance
N8N_RUNNERS_ENABLED=true
N8N_CONCURRENCY_PRODUCTION_LIMIT=10
NODE_OPTIONS=--max_old_space_size=4096

# Data Pruning
EXECUTIONS_DATA_PRUNE=true
EXECUTIONS_DATA_MAX_AGE=168

# Misc
N8N_DIAGNOSTICS_ENABLED=false
GENERIC_TIMEZONE=Asia/Seoul
TZ=Asia/Seoul
PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium
NODES_EXCLUDE=[]
NODE_FUNCTION_ALLOW_EXTERNAL=ajv,ajv-formats,puppeteer
```

**Worker 서비스 (n8n-worker):**

Main과 동일하되, 아래 항목 **제외**:
- `WEBHOOK_URL`
- `N8N_EDITOR_BASE_URL`

> **중요**: `N8N_ENCRYPTION_KEY`는 Main과 Worker가 **반드시 동일**해야 함!

### Step 6: 도메인 생성

Railway 대시보드 → Main 서비스 → **Settings** → **Networking** → **Generate Domain**

### 파일 구조

```
n8n-railway/
├── Dockerfile          # Main 서비스용
├── Dockerfile.worker   # Worker 서비스용
├── railway.json        # Main 빌드 설정
├── docker-compose.yml  # 로컬 개발용
├── .env.example        # 로컬 환경변수
└── .env.railway        # Railway 환경변수 참조
```

## Scaling

```bash
# Local: edit .env
WORKER_REPLICAS=3

# Railway: Dashboard → Worker → Settings → Replicas
```

## Troubleshooting

### Worker not processing jobs
1. Check `N8N_ENCRYPTION_KEY` is same across all services
2. Verify Redis connection
3. Check logs: `docker compose logs n8n-worker`

### Execute Command node not visible
Ensure `NODES_EXCLUDE=[]` is set

### Out of memory
Increase `NODE_MAX_MEMORY` (default: 4096)
