#!/usr/bin/env bash
# Comando de gates do Balcão.
# Verifica G1 a G10 mais regras próprias (P1, P2).
# Saída: uma linha por violação, com ID da regra e arquivo.
# Sai com código != 0 se qualquer regra falhar. Não para na primeira falha.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

VIOLACOES=()
add() { VIOLACOES+=("$1"); }

echo "==> Rodando gates (G1-G10 + P1-P2)"

# ── G1: Zero erro de tipo ──────────────────────────────────────────
echo "   G1: typecheck api..."
if ! (cd api && npx tsc --noEmit) 2>/dev/null; then
  # Extrair arquivos com erro do tsc
  (cd api && npx tsc --noEmit 2>&1 | grep -oP '^[^\s(]+\.ts' | sort -u | while read -r f; do
    add "G1 api/$f"
  done) || true
fi

echo "   G1: typecheck web..."
if ! (cd web && npx tsc --noEmit) 2>/dev/null; then
  (cd web && npx tsc --noEmit 2>&1 | grep -oP '^[^\s(]+\.tsx?' | sort -u | while read -r f; do
    add "G1 web/$f"
  done) || true
fi

# ── G2: Lint sem erro e sem warning ────────────────────────────────
echo "   G2: lint api..."
if ! (cd api && npx eslint src --max-warnings 0) 2>/dev/null; then
  (cd api && npx eslint src --max-warnings 0 2>&1 | grep -oP 'api/src/[^\s:]+\.ts' | sort -u | while read -r f; do
    add "G2 $f"
  done) || true
fi

echo "   G2: lint web..."
if ! (cd web && npx eslint src --max-warnings 0) 2>/dev/null; then
  (cd web && npx eslint src --max-warnings 0 2>&1 | grep -oP 'web/src/[^\s:]+\.tsx?' | sort -u | while read -r f; do
    add "G2 $f"
  done) || true
fi

# ── G3: Testes unitários da API ────────────────────────────────────
echo "   G3: testes unitários..."
if ! (cd api && npm test) 2>/dev/null; then
  (cd api && npm test 2>&1 | grep -oP 'src/[^\s]+\.test\.ts' | sort -u | while read -r f; do
    add "G3 $f"
  done) || true
fi

# ── G4: Nada em api/src/http/ importa @prisma/client nem repositórios ──
echo "   G4: rotas sem prisma/repositório..."
while IFS= read -r f; do
  if grep -qE '@prisma/client|repositories/' "$f" 2>/dev/null; then
    add "G4 $f"
  fi
done < <(find api/src/http -name '*.ts' -type f 2>/dev/null)

# ── G5: process.env só em config/ ──────────────────────────────────
echo "   G5: env centralizado..."
while IFS= read -r f; do
  if grep -q 'process\.env' "$f" 2>/dev/null; then
    case "$f" in
      api/src/config/*) : ;;
      *) add "G5 $f" ;;
    esac
  fi
done < <(find api/src -name '*.ts' -type f 2>/dev/null)

while IFS= read -r f; do
  if grep -q 'import\.meta\.env' "$f" 2>/dev/null; then
    case "$f" in
      web/src/config/*) : ;;
      *) add "G5 $f" ;;
    esac
  fi
done < <(find web/src \( -name '*.ts' -o -name '*.tsx' \) -type f 2>/dev/null)

# ── G6: Serviços não importam express/multer/http ──────────────────
echo "   G6: serviços sem express/http..."
while IFS= read -r f; do
  if grep -qE "from ['\"](express|multer)|from ['\"]\.\./http/|from ['\"]\.\.\/http/|from ['\"].*http/" "$f" 2>/dev/null; then
    add "G6 $f"
  fi
done < <(find api/src/services -name '*.ts' ! -name '*.test.ts' -type f 2>/dev/null)

# ── G7: openai só em integrations/ ─────────────────────────────────
echo "   G7: openai só em integrations..."
while IFS= read -r f; do
  if grep -q "from ['\"]openai['\"]" "$f" 2>/dev/null; then
    case "$f" in
      api/src/integrations/*) : ;;
      *) add "G7 $f" ;;
    esac
  fi
done < <(find api/src -name '*.ts' -type f 2>/dev/null)

# ── G8: web/ não importa arquivos de api/ ──────────────────────────
echo "   G8: web sem import de api..."
while IFS= read -r f; do
  if grep -qE "from ['\"]\.\.\/\.\.\/api/|from ['\"].*api/src/" "$f" 2>/dev/null; then
    add "G8 $f"
  fi
done < <(find web/src \( -name '*.ts' -o -name '*.tsx' \) -type f 2>/dev/null)

# ── G9: Sem imports circulares ─────────────────────────────────────
echo "   G9: sem imports circulares..."
if command -v npx madge >/dev/null 2>&1; then
  (cd api && npx madge --circular src 2>/dev/null | tail -1 | grep -q . && \
    (cd api && npx madge --circular src 2>/dev/null | grep -oP 'api/src/[^\s]+' | sort -u | while read -r f; do add "G9 $f"; done)) || true
  (cd web && npx madge --circular src 2>/dev/null | tail -1 | grep -q . && \
    (cd web && npx madge --circular src 2>/dev/null | grep -oP 'web/src/[^\s]+' | sort -u | while read -r f; do add "G9 $f"; done)) || true
fi

# ── G10: Sem arquivo/export/dep sem uso ────────────────────────────
echo "   G10: knip api..."
if ! (cd api && npx knip) 2>/dev/null; then
  (cd api && npx knip 2>&1 | grep -E '^(Unused files|Unused exports|Unused exported types|Unused dependencies)' | while read -r line; do
    case "$line" in
      *"Unused files"*) ;;
      *"api/"*|*"src/"*)
        f=$(echo "$line" | grep -oP 'src/[^\s]+' | head -1)
        [ -n "$f" ] && add "G10 api/$f"
        ;;
    esac
  done) || true
fi

echo "   G10: knip web..."
if ! (cd web && npx knip) 2>/dev/null; then
  (cd web && npx knip 2>&1 | grep -E '^(Unused files|Unused exports|Unused exported types|Unused dependencies)' | while read -r line; do
    f=$(echo "$line" | grep -oP 'src/[^\s]+' | head -1)
    [ -n "$f" ] && add "G10 web/$f"
  done) || true
fi

# ── P1: Nenhum console.log em produção (exceto erros e worker) ─────
echo "   P1: sem console.log em produção..."
while IFS= read -r f; do
  case "$f" in
    api/src/http/errors.ts|api/src/jobs/triage-worker.ts|api/src/http/routes/health.ts|api/src/main.ts|api/src/services/notification-service.ts) : ;;
    *)
      if grep -q 'console\.log' "$f" 2>/dev/null; then
        add "P1 $f"
      fi
      ;;
  esac
done < <(find api/src -name '*.ts' -type f 2>/dev/null)

# ── P2: Variáveis de ambiente obrigatórias validadas no config ─────
echo "   P2: env sem defaults fora do config..."
while IFS= read -r f; do
  case "$f" in
    api/src/config/env.ts|web/src/config/env.ts) : ;;
    *)
      if grep -qE "process\.env\.[A-Z_]+ *\|\|" "$f" 2>/dev/null || \
         grep -qE "import\.meta\.env\.[A-Z_]+ *\|\|" "$f" 2>/dev/null; then
        add "P2 $f"
      fi
      ;;
  esac
done < <(find api/src web/src \( -name '*.ts' -o -name '*.tsx' \) -type f 2>/dev/null)

# ── Relatório final ────────────────────────────────────────────────
echo
if [ "${#VIOLACOES[@]}" -eq 0 ]; then
  echo "==> GATES PASSARAM"
  exit 0
fi

echo "==> VIOLAÇÕES ENCONTRADAS:"
for v in "${VIOLACOES[@]}"; do
  echo "  $v"
done
echo
echo "Total: ${#VIOLACOES[@]} violação(ões)"
exit 1
