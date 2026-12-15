import { prisma } from '../repositories/prisma'

export class HealthService {
  async check() {
    await prisma.$queryRaw`SELECT 1`
    return { status: 'ok', db: 'ok' }
  }
}
