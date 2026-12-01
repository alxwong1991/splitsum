import {
  BadRequestException,
  ConflictException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import {
  lockAccountForIdempotency,
  requireIdempotencyKey,
} from '../common/idempotency';
import { PrismaService } from '../database/prisma.service';
import { Prisma } from '../generated/prisma/client';
import { lockOwnedGroup } from '../groups/group-lock';
import { accessibleGroup } from '../groups/group-access';
import { CreateBillDto } from './dto/create-bill.dto';
import { UpdateBillDto } from './dto/update-bill.dto';
import { EqualShare, splitEqually } from './equal-split';

const operation = 'bill.create';
const personSelect = { id: true, name: true, archived: true } as const;
const billSelect = {
  id: true,
  groupId: true,
  description: true,
  billDate: true,
  totalCents: true,
  currency: true,
  createdAt: true,
  version: true,
  payer: { select: personSelect },
  shares: {
    select: { amountCents: true, participant: { select: personSelect } },
    orderBy: { participant: { position: 'asc' } },
  },
} as const satisfies Prisma.BillSelect;

type SelectedBill = Prisma.BillGetPayload<{ select: typeof billSelect }>;

function response(bill: SelectedBill) {
  return { ...bill, billDate: bill.billDate.toISOString().slice(0, 10) };
}

function prepareBill(body: CreateBillDto) {
  const billDate = new Date(`${body.billDate}T00:00:00.000Z`);
  if (
    body.billDate.startsWith('0000-') ||
    Number.isNaN(billDate.getTime()) ||
    billDate.toISOString().slice(0, 10) !== body.billDate
  ) {
    throw new BadRequestException('Bill date must be a valid calendar date.');
  }
  return { billDate, participantIds: [...body.participantIds].sort() };
}

interface ExistingParticipants {
  payerId: string;
  shares: { participantId: string }[];
}

@Injectable()
export class BillsService {
  constructor(private readonly prisma: PrismaService) {}

  async create(
    ownerId: string,
    groupId: string,
    key: string | undefined,
    body: CreateBillDto,
  ) {
    const retryKey = requireIdempotencyKey(key);

    const { billDate, participantIds } = prepareBill(body);
    const normalizedGroupId = groupId.toLowerCase();
    const payload = JSON.stringify({
      groupId: normalizedGroupId,
      description: body.description,
      billDate: body.billDate,
      totalCents: body.totalCents,
      payerId: body.payerId,
      participantIds,
    });

    const result = await this.prisma.$transaction(async (tx) => {
      await lockAccountForIdempotency(tx, ownerId);
      await lockOwnedGroup(tx, ownerId, normalizedGroupId);

      const previous = await tx.idempotencyRequest.findUnique({
        where: { ownerId_operation_key: { ownerId, operation, key: retryKey } },
        select: { payload: true, billId: true },
      });
      if (previous) {
        if (previous.payload !== payload) {
          throw new ConflictException(
            'Idempotency-Key was already used for a different request.',
          );
        }
        if (!previous.billId) {
          throw new InternalServerErrorException('Invalid bill retry record.');
        }
        const bill = await tx.bill.findFirstOrThrow({
          where: {
            id: previous.billId,
            groupId: normalizedGroupId,
            group: { ownerId },
          },
          select: { ...billSelect, deletedAt: true },
        });
        const { deletedAt, ...fields } = bill;
        if (deletedAt !== null) {
          throw new ConflictException(
            'This request created a bill that has been deleted. Use a new key for a new bill.',
          );
        }
        return fields;
      }

      const shares = await this.calculateShares(tx, normalizedGroupId, body);
      const bill = await tx.bill.create({
        data: {
          groupId: normalizedGroupId,
          payerId: body.payerId,
          description: body.description,
          billDate,
          totalCents: body.totalCents,
        },
        select: { id: true },
      });
      await this.createShares(tx, normalizedGroupId, bill.id, shares);
      await tx.idempotencyRequest.create({
        data: { ownerId, operation, key: retryKey, payload, billId: bill.id },
      });
      return tx.bill.findUniqueOrThrow({
        where: { id: bill.id },
        select: billSelect,
      });
    });
    return response(result);
  }

  async list(accountId: string, groupId: string) {
    return this.prisma.$transaction(
      async (tx) => {
        const group = await tx.group.findFirst({
          where: { id: groupId, ...accessibleGroup(accountId) },
          select: { id: true },
        });
        if (!group) throw new NotFoundException('Group not found.');
        const bills = await tx.bill.findMany({
          where: {
            groupId,
            deletedAt: null,
            group: accessibleGroup(accountId),
          },
          select: billSelect,
          orderBy: [{ billDate: 'desc' }, { createdAt: 'desc' }, { id: 'asc' }],
        });
        return bills.map(response);
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
  }

  async detail(accountId: string, groupId: string, billId: string) {
    return this.prisma.$transaction(
      async (tx) => {
        const bill = await tx.bill.findFirst({
          where: {
            id: billId,
            groupId,
            deletedAt: null,
            group: accessibleGroup(accountId),
          },
          select: billSelect,
        });
        if (!bill) throw new NotFoundException('Bill not found.');
        return response(bill);
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
  }

  async update(
    ownerId: string,
    groupId: string,
    billId: string,
    body: UpdateBillDto,
  ) {
    const { billDate } = prepareBill(body);
    const result = await this.prisma.$transaction(async (tx) => {
      await lockOwnedGroup(tx, ownerId, groupId);
      const bill = await this.findForChange(tx, groupId, billId);
      if (bill.deletedAt !== null)
        throw new NotFoundException('Bill not found.');
      this.requireEditable(
        bill.group.hasEverHadSettlement,
        bill.version,
        body.expectedVersion,
      );
      if (bill.version === 2_147_483_647) {
        throw new ConflictException('Bill version limit reached.');
      }
      const shares = await this.calculateShares(tx, groupId, body, bill);
      await tx.billShare.deleteMany({ where: { groupId, billId } });
      await tx.bill.update({
        where: { id: billId },
        data: {
          description: body.description,
          billDate,
          totalCents: body.totalCents,
          payerId: body.payerId,
          version: { increment: 1 },
        },
      });
      await this.createShares(tx, groupId, billId, shares);
      return tx.bill.findUniqueOrThrow({
        where: { id: billId },
        select: billSelect,
      });
    });
    return response(result);
  }

  async remove(
    ownerId: string,
    groupId: string,
    billId: string,
    expectedVersion: number,
  ) {
    await this.prisma.$transaction(async (tx) => {
      await lockOwnedGroup(tx, ownerId, groupId);
      const bill = await this.findForChange(tx, groupId, billId);
      if (bill.deletedAt !== null) return;
      this.requireEditable(
        bill.group.hasEverHadSettlement,
        bill.version,
        expectedVersion,
      );
      await tx.bill.update({
        where: { id: billId },
        data: { deletedAt: new Date() },
      });
    });
  }

  private async findForChange(
    tx: Prisma.TransactionClient,
    groupId: string,
    billId: string,
  ) {
    const bill = await tx.bill.findFirst({
      where: { id: billId, groupId },
      select: {
        id: true,
        payerId: true,
        version: true,
        deletedAt: true,
        group: { select: { hasEverHadSettlement: true } },
        shares: { select: { participantId: true } },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found.');
    return bill;
  }

  private requireEditable(
    hasSettlement: boolean,
    version: number,
    expectedVersion: number,
  ) {
    if (hasSettlement) {
      throw new ConflictException(
        'Bills cannot be edited or deleted after any settlement has existed in this group.',
      );
    }
    if (version !== expectedVersion) {
      throw new ConflictException(
        'Bill has changed. Refresh before editing or deleting.',
      );
    }
  }

  private async calculateShares(
    tx: Prisma.TransactionClient,
    groupId: string,
    body: CreateBillDto,
    existing?: ExistingParticipants,
  ) {
    const selectedIds = new Set(body.participantIds);
    const requiredIds = [...new Set([body.payerId, ...selectedIds])];
    const participants = await tx.participant.findMany({
      where: { groupId, id: { in: requiredIds } },
      select: { id: true, position: true, archived: true },
    });
    if (participants.length !== requiredIds.length) {
      throw new BadRequestException(
        'Payer and split participants must belong to this group.',
      );
    }
    const previousIds = new Set(
      existing?.shares.map((share) => share.participantId),
    );
    for (const participant of participants) {
      if (
        participant.archived &&
        ((participant.id === body.payerId &&
          participant.id !== existing?.payerId) ||
          (selectedIds.has(participant.id) && !previousIds.has(participant.id)))
      ) {
        throw new BadRequestException(
          'Archived participants can only be kept in their existing payer or split roles.',
        );
      }
    }
    return splitEqually(
      body.totalCents,
      participants.filter((participant) => selectedIds.has(participant.id)),
    );
  }

  private createShares(
    tx: Prisma.TransactionClient,
    groupId: string,
    billId: string,
    shares: EqualShare[],
  ) {
    return tx.billShare.createMany({
      data: shares.map((share) => ({
        billId,
        groupId,
        participantId: share.participantId,
        amountCents: share.amountCents,
      })),
    });
  }
}
