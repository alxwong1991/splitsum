import {
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { calculateDirectBalances } from '../balances/direct-balances';
import { PrismaService } from '../database/prisma.service';
import { Prisma } from '../generated/prisma/client';
import { accessibleGroup } from '../groups/group-access';
import { GroupSummaryResponseDto } from './dto/group-summary-response.dto';

function formatHkd(cents: number): string {
  if (!Number.isSafeInteger(cents) || cents < 0) {
    throw new InternalServerErrorException(
      'A summary amount is invalid or exceeds the supported range.',
    );
  }
  const amount = BigInt(cents);
  return `HKD ${amount / 100n}.${(amount % 100n).toString().padStart(2, '0')}`;
}

function singleLine(name: string): string {
  return name.replace(/\s+/gu, ' ').trim();
}

@Injectable()
export class SummariesService {
  constructor(private readonly prisma: PrismaService) {}

  async group(
    accountId: string,
    groupId: string,
  ): Promise<GroupSummaryResponseDto> {
    // Repeatable read keeps bill totals, payments, and debts in one snapshot.
    return this.prisma.$transaction(
      async (tx) => {
        const group = await tx.group.findFirst({
          where: { id: groupId, ...accessibleGroup(accountId) },
          select: {
            id: true,
            name: true,
            participants: {
              orderBy: { position: 'asc' },
              select: {
                id: true,
                name: true,
                position: true,
                archived: true,
              },
            },
          },
        });
        if (!group) throw new NotFoundException('Group not found.');

        const bills = await tx.bill.aggregate({
          where: { groupId: group.id, deletedAt: null },
          _count: { _all: true },
          _sum: { totalCents: true },
        });
        const settlements = await tx.settlement.aggregate({
          where: { groupId: group.id },
          _count: { _all: true },
          _sum: { amountCents: true },
        });
        const balances = await calculateDirectBalances(tx, group.id);
        const participants = new Map(
          group.participants.map((person) => [person.id, person]),
        );
        const label = (id: string): string => {
          const person = participants.get(id);
          if (!person) {
            throw new InternalServerErrorException(
              'Invalid summary participant.',
            );
          }
          return `${singleLine(person.name)} (participant ${person.position + 1}${person.archived ? ', archived' : ''})`;
        };
        const generatedAt = new Date().toISOString();
        const lines = [
          `SplitSum - ${singleLine(group.name)}`,
          `Generated at: ${generatedAt} (UTC)`,
          'Currency: HKD',
          `Bills: ${bills._count._all}`,
          `Total spending: ${formatHkd(bills._sum.totalCents ?? 0)}`,
          `Recorded settlements: ${settlements._count._all}`,
          `Total recorded payments: ${formatHkd(settlements._sum.amountCents ?? 0)}`,
          '',
          'Outstanding direct debts:',
          ...(balances.length === 0
            ? ['No outstanding direct debts.']
            : balances.map(
                (debt) =>
                  `${label(debt.fromParticipant.id)} owes ${label(debt.toParticipant.id)}: ${formatHkd(debt.amountCents)}`,
              )),
          '',
          'Direct debts are not offset or rerouted.',
          'Recorded payments reduce debts, not total spending.',
          'Settlements are manually recorded. SplitSum does not transfer money or verify payments.',
        ];
        return {
          groupId: group.id,
          currency: 'HKD',
          generatedAt,
          text: lines.join('\n'),
        };
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
  }
}
