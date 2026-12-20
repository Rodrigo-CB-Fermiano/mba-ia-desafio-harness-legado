#!/usr/bin/env bash
# Derrubar uma cópia do Balcão iniciada por ./scripts/subir.sh.
# Uso: ./scripts/derrubar.sh [copia-sufixo]

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COPIA="${1:-}"
PORT_OFFSET="${BALECO_PORT_OFFSET:-0}"

BASE_API=4000
BASE_FRONT=5173
API_PORT=$((BASE_API + PORT_OFFSET))
FRONT_PORT=$((BASE_FRONT + PORT_OFFSET))

echo "==> Derrubando Balcão (copia=${COPIA:-padrao})"

# Parar processos da API e worker desta cópia
pkill -f "tsx.*src/main.ts" 2>/dev/null || true
pkill -f "triage-worker" 2>/dev/null || true
pkill -f "vite.*$FRONT_PORT" 2>/dev/null || true

sleep 1

echo "==> Derrubado com sucesso."
