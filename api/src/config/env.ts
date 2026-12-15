import { z } from 'zod'

const schema = z.object({
  DATABASE_URL: z.string().min(1).optional(),
  DATABASE_URL_TEST: z.string().min(1).optional(),
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  JWT_SECRET: z.string().min(1).default('dev-secret'),
  AI_MODE: z.enum(['fake', 'openai']).default('fake'),
  OPENAI_API_KEY: z.string().default(''),
  UPLOAD_DIR: z.string().min(1).default('/tmp/balcao/uploads'),
  PORT: z.string().min(1).default('4000'),
  TRIAGE_INTERVAL_MS: z.string().min(1).default('2000'),
})

export const env = schema.parse(process.env)

export const isOpenAI = env.AI_MODE === 'openai'
