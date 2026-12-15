import { Router } from 'express'
import { asyncHandler } from '../errors'
import { requireAuth, AuthenticatedRequest } from '../middlewares/auth'
import { createContainer } from '../../services/container'

const router = Router()
const { attachmentService } = createContainer()

router.get(
  '/:id/download',
  requireAuth,
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const { attachment, filePath } = await attachmentService.getForDownload(req.user!, req.params.id)
    const asciiName = attachment.originalName.replace(/[^\x20-\x7e]/g, '_').replace(/"/g, '')
    res.setHeader('Content-Type', attachment.mimeType)
    res.setHeader(
      'Content-Disposition',
      `attachment; filename="${asciiName}"; filename*=UTF-8''${encodeURIComponent(attachment.originalName)}`,
    )
    res.sendFile(filePath)
  }),
)

export default router
