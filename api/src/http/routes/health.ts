import { Router } from 'express'
import { HealthService } from '../../services/health-service'

const router = Router()
const healthService = new HealthService()

router.get('/', async (_req, res) => {
  try {
    const result = await healthService.check()
    res.json(result)
  } catch (err) {
    console.log('health: banco fora', err)
    res.status(503).json({ error: 'db_unavailable', message: 'Banco de dados não responde' })
  }
})

export default router
