#!/usr/bin/env bash
# Subir o Balcão inteiro a partir de um clone limpo.
# Uso: ./scripts/subir.sh [copia-sufixo]
#   copia-sufixo: sufixo para isolar múltiplas cópias (ex: a, b). Padrão: vazio.
#
# Informa: endereços da API, front, banco e pasta de anexos.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COPIA="${1:-}"
PORT_OFFSET="${BALECO_PORT_OFFSET:-0}"

# Portas base
BASE_PG=5432
BASE_API=4000
BASE_FRONT=5173

PG_PORT=$((BASE_PG + PORT_OFFSET))
API_PORT=$((BASE_API + PORT_OFFSET))
FRONT_PORT=$((BASE_FRONT + PORT_OFFSET))

DB_NAME="balcao${COPIA:+_$COPIA}"
UPLOAD_DIR="/tmp/balcao/uploads${COPIA:+_$COPIA}"
ENV_FILE="$REPO_ROOT/api/.env"

echo "==> Subindo Balcão (copia=${COPIA:-padrao})"
echo "    API porta: $API_PORT | Front porta: $FRONT_PORT | Banco: $DB_NAME | Anexo: $UPLOAD_DIR"

# 1. Postgres (sobe apenas se ainda não estiver no ar)
if ! docker compose -f "$REPO_ROOT/docker-compose.yml" ps -q db 2>/dev/null | grep -q .; then
  echo "==> Subindo Postgres (docker compose)..."
  docker compose -f "$REPO_ROOT/docker-compose.yml" up -d
  echo "    Aguardando Postgres ficar pronto..."
  for i in $(seq 1 30); do
    if docker compose -f "$REPO_ROOT/docker-compose.yml" exec -T db pg_isready -U balcao >/dev/null 2>&1; then
      break
    fi
    sleep 1
  done
else
  echo "==> Postgres já está no ar."
fi

# 2. Criar banco para esta cópia (idempotente)
echo "==> Garantindo banco '$DB_NAME'..."
docker compose -f "$REPO_ROOT/docker-compose.yml" exec -T db psql -U balcao -tc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" | grep -q 1 \
  || docker compose -f "$REPO_ROOT/docker-compose.yml" exec -T db psql -U balcao -c "CREATE DATABASE $DB_NAME"

# 3. Instalar dependências
echo "==> Instalando dependências (api e web)..."
(cd "$REPO_ROOT/api" && npm ci)
(cd "$REPO_ROOT/web" && npm ci)

# 4. Criar .env da API para esta cópia
echo "==> Configurando .env da API..."
cat > "$ENV_FILE" <<ENV
DATABASE_URL=postgresql://balcao:balcao@localhost:$PG_PORT/$DB_NAME
DATABASE_URL_TEST=postgresql://balcao:balcao@localhost:$PG_PORT/balcao_test
JWT_SECRET=dev-secret
AI_MODE=fake
OPENAI_API_KEY=
UPLOAD_DIR=$UPLOAD_DIR
PORT=$API_PORT
TRIAGE_INTERVAL_MS=2000
ENV

# 5. Gerar Prisma Client
echo "==> Gerando Prisma Client..."
(cd "$REPO_ROOT/api" && npx prisma generate)

# 6. Migrations (idempotente)
echo "==> Rodando migrations..."
(cd "$REPO_ROOT/api" && DATABASE_URL="postgresql://balcao:balcao@localhost:$PG_PORT/$DB_NAME" npx prisma migrate deploy)

# 7. Seed (idempotente - ignora erro de unique constraint)
echo "==> Rodando seed..."
set +e
(cd "$REPO_ROOT/api" && DATABASE_URL="postgresql://balcao:balcao@localhost:$PG_PORT/$DB_NAME" npx tsx --env-file=.env prisma/seed.ts) 2>/dev/null
set -e

# 8. Subir API (background)
echo "==> Subindo API na porta $API_PORT..."
if ! pgrep -f "tsx.*src/main.ts" >/dev/null 2>&1; then
  (cd "$REPO_ROOT/api" && PORT=$API_PORT DATABASE_URL="postgresql://balcao:balcao@localhost:$PG_PORT/$DB_NAME" nohup npx tsx --env-file=.env src/main.ts > /tmp/balcao-api${COPIA:+_$COPIA}.log 2>&1 &)
  sleep 2
else
  echo "    API já está rodando."
fi

# 9. Subir worker (background)
echo "==> Subindo worker de triagem..."
if ! pgrep -f "triage-worker" >/dev/null 2>&1; then
  (cd "$REPO_ROOT/api" && DATABASE_URL="postgresql://balcao:balcao@localhost:$PG_PORT/$DB_NAME" nohup npx tsx --env-file=.env src/jobs/triage-worker.ts > /tmp/balcao-worker${COPIA:+_$COPIA}.log 2>&1 &)
else
  echo "    Worker já está rodando."
fi

# 10. Subir front (background)
echo "==> Subindo front na porta $FRONT_PORT..."
if ! pgrep -f "vite" >/dev/null 2>&1; then
  (cd "$REPO_ROOT/web" && VITE_API_URL="http://localhost:$API_PORT" nohup npx vite --port $FRONT_PORT --host > /tmp/balcao-web${COPIA:+_$COPIA}.log 2>&1 &)
  sleep 3
else
  echo "    Front já está rodando."
fi

echo
# Configurar hook do Git (ativo após a subida, sem passo extra)
echo "==> Configurando hook do Git..."
git -C "$REPO_ROOT" config core.hooksPath .husky

echo "==> Balcão subido com sucesso!"
echo "    API:   http://localhost:$API_PORT"
echo "    Front: http://localhost:$FRONT_PORT"
echo "    Banco: $DB_NAME (postgres://balcao:balcao@localhost:$PG_PORT/$DB_NAME)"
echo "    Anexos: $UPLOAD_DIR"
echo "    Contas: admin@balcao.dev / agente@balcao.dev / cliente@balcao.dev (senha: X@123)"
