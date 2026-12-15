import { ticketRepository } from '../repositories/ticket-repository'
import { replyRepository } from '../repositories/reply-repository'
import { attachmentRepository } from '../repositories/attachment-repository'
import { userRepository } from '../repositories/user-repository'
import { TicketService } from './ticket-service'
import { AttachmentService } from './attachment-service'
import { AuthService } from './auth-service'
import { StatsService } from './stats-service'
import { HealthService } from './health-service'

export function createContainer() {
  const ticketService = new TicketService(ticketRepository, replyRepository)
  const attachmentService = new AttachmentService(attachmentRepository, ticketService)
  const authService = new AuthService(userRepository)
  const statsService = new StatsService()
  const healthService = new HealthService()
  return { ticketService, attachmentService, authService, statsService, healthService }
}
