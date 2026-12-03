import { Prisma } from '../generated/prisma/client';

export function accessibleGroup(accountId: string): Prisma.GroupWhereInput {
  // Use in group-scoped reads: archived members lose access, owners retain it.
  return {
    OR: [
      { ownerId: accountId },
      { participants: { some: { accountId, archived: false } } },
    ],
  };
}
