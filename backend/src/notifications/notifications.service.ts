import {
  ConflictException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';
import { Prisma } from '../generated/prisma/client';
import { ListNotificationsQueryDto } from './dto/list-notifications-query.dto';

const notificationSelect = {
  id: true,
  type: true,
  createdAt: true,
  readAt: true,
  invitationId: true,
  billId: true,
  actorName: true,
  bill: { select: { groupId: true, group: { select: { name: true } } } },
  invitation: {
    select: {
      groupId: true,
      status: true,
      group: { select: { name: true } },
      recipient: { select: { email: true } },
    },
  },
} as const satisfies Prisma.NotificationSelect;

type SelectedNotification = Prisma.NotificationGetPayload<{
  select: typeof notificationSelect;
}>;

function response({ invitation, bill, ...notification }: SelectedNotification) {
  if (notification.type === 'BILL_CREATED') {
    if (!bill || !notification.actorName) {
      throw new InternalServerErrorException('Invalid bill notification.');
    }
    return {
      ...notification,
      groupId: bill.groupId,
      groupName: bill.group.name,
      invitationStatus: null,
      inviteeEmail: null,
    };
  }
  if (!invitation) {
    throw new InternalServerErrorException('Invalid invitation notification.');
  }
  return {
    ...notification,
    groupId: invitation.groupId,
    groupName: invitation.group.name,
    invitationStatus: invitation.status,
    inviteeEmail:
      notification.type === 'INVITATION_RECEIVED'
        ? null
        : invitation.recipient.email,
  };
}

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(accountId: string, query: ListNotificationsQueryDto) {
    let olderThan: Prisma.NotificationWhereInput = {};
    if (query.before) {
      const cursor = await this.prisma.notification.findFirst({
        where: { id: query.before, recipientId: accountId },
        select: { id: true, createdAt: true },
      });
      if (!cursor) throw new NotFoundException('Notification not found.');
      olderThan = {
        OR: [
          { createdAt: { lt: cursor.createdAt } },
          { createdAt: cursor.createdAt, id: { lt: cursor.id } },
        ],
      };
    }
    const notifications = await this.prisma.notification.findMany({
      where: { recipientId: accountId, ...olderThan },
      select: notificationSelect,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
    });
    const items = notifications.slice(0, query.limit).map(response);
    return {
      items,
      nextCursor:
        notifications.length > query.limit ? items[items.length - 1].id : null,
    };
  }

  async unreadCount(accountId: string) {
    const count = await this.prisma.notification.count({
      where: { recipientId: accountId, readAt: null },
    });
    return { count };
  }

  async remove(accountId: string, notificationId: string) {
    await this.prisma.$transaction(async (tx) => {
      const deleted = await tx.notification.deleteMany({
        where: {
          id: notificationId,
          recipientId: accountId,
          readAt: { not: null },
        },
      });
      if (deleted.count > 0) return;
      const notification = await tx.notification.findFirst({
        where: { id: notificationId, recipientId: accountId },
        select: { id: true },
      });
      if (!notification) throw new NotFoundException('Notification not found.');
      throw new ConflictException(
        'Mark the notification as read before deleting it.',
      );
    });
  }

  async markRead(accountId: string, notificationId: string) {
    return this.prisma.$transaction(async (tx) => {
      await tx.notification.updateMany({
        where: { id: notificationId, recipientId: accountId, readAt: null },
        data: { readAt: new Date() },
      });
      const notification = await tx.notification.findFirst({
        where: { id: notificationId, recipientId: accountId },
        select: notificationSelect,
      });
      if (!notification) throw new NotFoundException('Notification not found.');
      return response(notification);
    });
  }
}
