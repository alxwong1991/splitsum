import { NotFoundException } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client';
import { accessibleGroup } from './group-access';

export async function lockOwnedGroup(
  tx: Prisma.TransactionClient,
  ownerId: string,
  groupId: string,
): Promise<void> {
  // Serialize changes to participants, bills, and settlements within a group.
  const updated = await tx.group.updateMany({
    where: { id: groupId, ownerId },
    data: { nextParticipantPosition: { increment: 0 } },
  });
  if (!updated.count) throw new NotFoundException('Group not found.');
}

export async function lockAccessibleGroup(
  tx: Prisma.TransactionClient,
  accountId: string,
  groupId: string,
): Promise<void> {
  const updated = await tx.group.updateMany({
    where: { id: groupId, ...accessibleGroup(accountId) },
    data: { nextParticipantPosition: { increment: 0 } },
  });
  if (!updated.count) throw new NotFoundException('Group not found.');
  // Recheck membership after waiting for a concurrent archive to release the lock.
  const group = await tx.group.findFirst({
    where: { id: groupId, ...accessibleGroup(accountId) },
    select: { id: true },
  });
  if (!group) throw new NotFoundException('Group not found.');
}
