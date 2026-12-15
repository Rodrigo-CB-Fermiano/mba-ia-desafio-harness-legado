# Balcão

Central de chamados. Clientes abrem chamados, uma IA faz a triagem (categoria e prioridade) em segundo plano, atendentes assumem, respondem e resolvem, e o admin acompanha as estatísticas.

Este repositório tem o **harness** instalado: scripts de ambiente, gates de arquitetura, hook de commit e documentação para agentes. O foco não é reescrever o sistema, mas fazer qualquer agente conseguir subir, mexer no código e provar que não quebrou nada — sem ninguém do lado.

## Pré-requisitos

- Node.js 22 ou superior
- Docker com `docker compose`
- Bash (Linux, macOS ou WSL no Windows)

## Como rodar

### Subir uma cópia

A partir de um clone limpo, rode:

```bash
./scripts/subir.sh [sufixo]
```

`sufixo` é opcional e isola múltiplas cópias na mesma máquina (ex.: `./scripts/subir.sh a` e `./scripts/subir.sh b`). Cada cópia usa portas, banco e pasta de anexos próprios.

O comando imprime:

- endereço da API (ex.: `http://localhost:4000`)
- endereço do front (ex.: `http://localhost:5173`)
- banco (ex.: `balcao` em `postgres://balcao:balcao@localhost:5432/balcao`)
- pasta de anexos (ex.: `/tmp/balcao/uploads`)
- contas da seed

Rodar a subida de novo na mesma cópia, sem derrubar, funciona sem duplicar a seed.

### Derrubar uma cópia

```bash
./scripts/derrubar.sh [sufixo]
```

Encerra apenas o que a subida dessa cópia iniciou, sem afetar outras cópias.

### Portões (gates)

```bash
./scripts/gates.sh
```

Roda G1 a G10 mais as regras próprias P1 e P2. Não para na primeira falha; lista todas as violações com ID da regra e arquivo. Sai com código diferente de zero se alguma regra falhar.

## Contas da seed

| Papel | E-mail | Senha |
|---|---|---|
| admin | `admin@balcao.dev` | `Admin@123` |
| atendente | `agente@balcao.dev` | `Agente@123` |
| cliente | `cliente@balcao.dev` | `Cliente@123` |

A IA roda em modo fake por padrão (`AI_MODE=fake`), sem necessidade de chave de IA.

## Gates

Um único comando (`./scripts/gates.sh`) verifica todas as invariantes. Saída: uma linha por violação, com ID da regra e arquivo.

| Regra | Invariante | Ferramenta |
|---|---|---|
| G1 | Zero erro de tipo em `api/` e `web/` | `tsc --noEmit` |
| G2 | Lint sem erro e sem warning | `eslint --max-warnings 0` |
| G3 | Testes unitários da API passam | `vitest run` |
| G4 | `api/src/http/` não importa `@prisma/client` nem `repositories/` | varredura de texto |
| G5 | `process.env` (API) e `import.meta.env` (web) só em `config/` | varredura de texto |
| G6 | `api/src/services/` não importa `express`, `multer` nem `http/` | varredura de texto |
| G7 | `openai` só é importado em `api/src/integrations/` | varredura de texto |
| G8 | `web/` não importa arquivos de `api/` | varredura de texto |
| G9 | Sem imports circulares | madge (quando disponível) |
| G10 | Sem arquivo/export/dep sem uso | knip |
| P1 | Sem `console.log` fora de erros e worker | varredura de texto |
| P2 | Sem defaults de env fora de `config/` | varredura de texto |

### Regras próprias (P1 e P2)

**P1 — Sem `console.log` em produção.**
Motivo: logs sujos no HTTP mascaram erros reais.
Exemplo de violação: adicionar `console.log('x')` em qualquer arquivo de `api/src/http/` (exceto `errors.ts`). Aplique um patch criando `api/src/http/routes/foo.ts` com `console.log('teste')` e rode `./scripts/gates.sh` — deve falhar com `P1`.

**P2 — Sem defaults de variável de ambiente fora do `config/`.**
Motivo: defaults espalhados escondem configuração ausente e tornam cópias difíceis de isolar.
Exemplo de violação: adicionar `process.env.FOO || 'bar'` em qualquer arquivo fora de `api/src/config/` ou `web/src/config/`. Aplique um patch criando `api/src/services/foo.ts` com `const x = process.env.FOO || 'bar'` e rode `./scripts/gates.sh` — deve falhar com `P2`.

## Decisões

**Isolamento de cópias (worktrees):** cada cópia recebe sufixo próprio que altera portas (API, front), nome do banco Postgres e pasta de anexos (`/tmp/balcao/uploads_<sufixo>`). O front lê `VITE_API_URL` da porta da sua própria API. Cada front conversa apenas com a API da sua cópia.

**Correção de violações existentes:** as regras G4, G5, G6 e G7 exigiam refatoração real (não supressão):
- `HttpError` e tipos de upload foram movidos para `api/src/domain/errors.ts`, desacolando services de http (G6).
- `HealthService` e `StatsService` encapsulam o Prisma, removendo `@prisma/client` das rotas (G4).
- `env.ts` centraliza toda leitura de variável de ambiente (G5).
- `openai` só é importado em `api/src/integrations/ai-client.ts` (G7).

**Documentação para agentes:** `CLAUDE.md` foi desativado e aponta para `AGENTS.md`, que é o índice enxuto (≤60 linhas) com comandos, contas da seed, regras de camada e onde está o detalhe.

## Registro de incidentes

Veja `docs/incidentes.md` — erros reais cometidos pelos agentes e as mudanças no harness que impedem a repetição de cada um.

## Testes

**Unitários (API, sem banco):**

```bash
cd api && npm test
```

**Caixa-preta:** com a API e o worker no ar, a partir da raiz:

```bash
cd blackbox && npm ci && API_URL=http://localhost:4000 npm test
```

## O que não pode mudar

A API HTTP (rotas, corpos, status, códigos de erro), as contas da seed, o modo fake da IA por padrão e as pastas fixas (`api/src/main.ts`, `api/src/config/`, `api/src/http/`, `api/src/services/`, `api/src/repositories/`, `api/src/integrations/`, `api/src/jobs/triage-worker.ts`, `web/src/`, `web/src/main.tsx` e `api/src/**/*.test.ts`).
