# Registro de Incidentes

Erros reais cometidos durante a instalação do harness e as mudanças feitas para impedir que se repitam.

## 1. process.env espalhado pelo código (violou G5)

**O que aconteceu:** `process.env` aparecia em rotas, serviços, middlewares e worker (ex: `api/src/http/middlewares/auth.ts`, `api/src/jobs/triage-worker.ts`, `api/src/services/attachment-service.ts`). Cada agente que lia o código aprendia que podia pegar variável de ambiente em qualquer lugar.

**Mudança no harness:** Centralizar toda leitura de `process.env` (API) e `import.meta.env` (web) nos arquivos `api/src/config/env.ts` e `web/src/config/env.ts`. Qualquer código fora de `config/` que tente ler `process.env` diretamente é barrado pelo gate G5.

**Commit:** b10f03b

## 2. Serviços importando Express/multer (violou G6)

**O que aconteceu:** `api/src/services/attachment-service.ts` importava `type { Request } from 'express'` e a rota importava `multer` e `openai`. Serviços de negócio conheciam detalhes da camada HTTP, acoplando camadas.

**Mudança no harness:** Mover `HttpError` e tipos de upload para `api/src/domain/errors.ts` (que nem services nem http importam entre si de forma proibida). Criar `api/src/services/container.ts` para injeção de dependência. O gate G6 barra serviços que importem `express`, `multer` ou módulos de `http/`.

**Commit:** b10f03b

## 3. Rotas de HTTP importando Prisma diretamente (violou G4)

**O que aconteceu:** `api/src/http/routes/health.ts` e `stats.ts` importavam `@prisma/client` e usavam o PrismaClient direto, misturando camada de apresentação com acesso a dados.

**Mudança no harness:** Criar serviços de domínio (`HealthService`, `StatsService`) em `api/src/services/` que encapsulam o acesso ao Prisma. As rotas só chamam os serviços. O gate G4 barra qualquer import de `@prisma/client` ou `repositories/` dentro de `api/src/http/`.

**Commit:** b10f03b
