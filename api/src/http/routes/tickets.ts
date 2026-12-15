import { Router } from 'express'
import multer from 'multer'
import { asyncHandler, HttpError } from '../errors'
import { requireAuth, AuthenticatedRequest } from '../middlewares/auth'
import { createContainer } from '../../services/container'
import { suggestReply } from '../../integrations/ai-client'
import { env } from '../../config/env'

const router = Router()
const { ticketService, attachmentService, authService } = createContainer()
const upload = multer({ storage: multer.memoryStorage() })

type TicketJson = {
  id: string
  title: string
  description: string
  status: string
  category: string | null
  priority: string | null
  triageStatus: string
  customerId: string
  assigneeId: string | null
  createdAt: Date
  updatedAt: Date
}

type ReplyJson = {
  id: string
  ticketId: string
  authorId: string
  body: string
  createdAt: Date
  author: { id: string; name: string; role: string }
}

function toTicketJson(t: TicketJson) {
  return {
    id: t.id,
    title: t.title,
    description: t.description,
    status: t.status,
    category: t.category,
    priority: t.priority,
    triageStatus: t.triageStatus,
    customerId: t.customerId,
    assigneeId: t.assigneeId,
    createdAt: t.createdAt.toISOString(),
    updatedAt: t.updatedAt.toISOString(),
  }
}

function toReplyJson(r: ReplyJson) {
  return {
    id: r.id,
    ticketId: r.ticketId,
    authorId: r.authorId,
    body: r.body,
    createdAt: r.createdAt.toISOString(),
    author: r.author,
  }
}

router.use(requireAuth)

router.get(
  '/',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const result = await ticketService.list(req.user!, req.query)
    res.json({ ...result, items: result.items.map(toTicketJson) })
  }),
)

router.post(
  '/',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const ticket = await ticketService.create(req.user!, req.body)
    res.status(201).json(toTicketJson(ticket))
  }),
)

router.get(
  '/:id',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const ticket = await ticketService.getDetails(req.user!, req.params.id)
    if (!ticket) throw new HttpError(404, 'not_found', 'Chamado não encontrado')
    res.json({
      ...toTicketJson(ticket),
      replies: ticket.replies.map(toReplyJson),
      attachments: ticket.attachments,
    })
  }),
)

router.post(
  '/:id/assign',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const ticket = await ticketService.assign(req.user!, req.params.id)
    res.json(toTicketJson(ticket))
  }),
)

router.post(
  '/:id/resolve',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const ticket = await ticketService.resolve(req.user!, req.params.id)
    res.json(toTicketJson(ticket))
  }),
)

router.post(
  '/:id/replies',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const reply = await ticketService.addReply(req.user!, req.params.id, req.body)
    res.status(201).json(toReplyJson(reply))
  }),
)

router.post(
  '/:id/attachments',
  upload.single('file'),
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    const file = req.file
    if (!file) throw new HttpError(422, 'validation_error', 'Envie o arquivo no campo file')
    const attachment = await attachmentService.upload(
      { user: req.user!, file },
      req.params.id,
    )
    res.status(201).json(attachment)
  }),
)

router.post(
  '/:id/suggest-reply',
  asyncHandler(async (req: AuthenticatedRequest, res) => {
    if (req.user!.role === 'customer') {
      throw new HttpError(403, 'forbidden', 'Só atendentes e admins podem pedir sugestão')
    }
    const ticket = await ticketService.getById(req.user!, req.params.id)
    const customerName = await authService.getUserName(ticket.customerId)

    if (env.AI_MODE === 'openai') {
      const suggestion = await suggestReply({
        customerName,
        title: ticket.title,
        description: ticket.description,
      })
      return res.json({ suggestion })
    }

    res.json({
      suggestion: `Olá, ${customerName}! Recebemos o seu chamado "${ticket.title}" e a nossa equipe já está analisando.`,
    })
  }),
)

export default router
