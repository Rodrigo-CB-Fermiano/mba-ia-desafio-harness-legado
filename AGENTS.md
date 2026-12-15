# Balcão - Guia do Agente

Este é um projeto legado com harness instalado. Leia este arquivo antes de mexer em qualquer coisa.

## Subir / derrubar

- `./scripts/subir.sh [sufixo]` - sobe API, worker, front, banco e seed. Informe sufixo (ex: `a`, `b`) para isolar múltiplas cópias.
- `./scripts/derrubar.sh [sufixo]` - derruba apenas a cópia informada.
- A subida imprime: API, front, banco e pasta de anexos da cópia.

## Portões (gates)

- `./scripts/gates.sh` - roda G1 a G10 mais regras P1 e P2. Não para na primeira falha.
- Um hook Git (`.husky/pre-commit`) roda tipo + lint antes de cada commit.

## Contas da seed

| Papel | E-mail | Senha |
|---|---|---|
| admin | admin@balcao.dev | Admin@123 |
| atendente | agente@balcao.dev | Agente@123 |
| cliente | cliente@balcao.dev | Cliente@123 |

## Regras de camada (onde mexer)

- `api/src/config/env.ts` - única fonte de `process.env` na API (G5).
- `web/src/config/env.ts` - única fonte de `import.meta.env` no front (G5).
- `api/src/http/` - apenas rotas e middlewares. Nunca importe `@prisma/client` nem `repositories/` aqui (G4).
- `api/src/services/` - regras de negócio. Nunca importe `express`, `multer` nem módulos de `http/` (G6).
- `api/src/integrations/` - único lugar que importa `openai` (G7).
- `web/src/` - nunca importe de `api/` (G8).

## Detalhe

- `README.md` - para humanos (como rodar, gates, decisões, incidentes).
- `docs/incidentes.md` - erros reais e mudanças no harness.
- `CLAUDE.md` - aponta para este arquivo.
