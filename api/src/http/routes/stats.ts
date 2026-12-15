import { Router } from 'express'
import { requireAuth, requireRole } from '../middlewares/auth'
import { StatsService } from '../../services/stats-service'

const router = Router()
const statsService = new StatsService()

router.get('/', requireAuth, requireRole('admin'), async (_req, res, next) => {
  try {
    const result = await statsService.getStats()
    res.json(result)
  } catch (err) {
    next(err)
  }
})

export default router
