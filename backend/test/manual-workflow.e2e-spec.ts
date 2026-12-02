import { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { ThrottlerGuard } from '@nestjs/throttler';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { AuthResponseDto } from '../src/auth/dto/auth-response.dto';
import { BalanceResponseDto } from '../src/balances/dto/balance-response.dto';
import { BillResponseDto } from '../src/bills/dto/bill-response.dto';
import { configureApp } from '../src/configure-app';
import { PrismaService } from '../src/database/prisma.service';
import { GroupResponseDto } from '../src/groups/dto/group-response.dto';
import { ParticipantResponseDto } from '../src/groups/dto/participant-response.dto';
import { AcceptedInvitationResponseDto } from '../src/invitations/dto/accepted-invitation-response.dto';
import { OwnerInvitationResponseDto } from '../src/invitations/dto/owner-invitation-response.dto';

describe('Core manual workflow with PostgreSQL', () => {
  let app: NestExpressApplication;
  let prisma: PrismaService;
  let owner: AuthResponseDto;
  let member: AuthResponseDto;
  let other: AuthResponseDto;
  const accountIds: string[] = [];
  const groupIds: string[] = [];
  const password = 'Synthetic core workflow passphrase!';

  beforeAll(async () => {
    if (
      !process.env.DATABASE_URL ||
      new URL(process.env.DATABASE_URL).pathname !== '/splitsum_test'
    ) {
      throw new Error('Core workflow tests require splitsum_test.');
    }
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(ThrottlerGuard)
      .useValue({ canActivate: () => true })
      .compile();
    app = module.createNestApplication<NestExpressApplication>({
      bodyParser: false,
    });
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);

    async function register(): Promise<AuthResponseDto> {
      const email = `core-${randomUUID()}@example.invalid`;
      const registered = await request(app.getHttpServer())
        .post('/auth/register')
        .send({ email, password })
        .expect(201);
      const auth: AuthResponseDto = registered.body;
      accountIds.push(auth.user.id);
      const login = await request(app.getHttpServer())
        .post('/auth/login')
        .send({ email, password })
        .expect(200);
      return login.body;
    }
    owner = await register();
    member = await register();
    other = await register();
  });

  function get(path: string, token = owner.accessToken) {
    return request(app.getHttpServer())
      .get(path)
      .auth(token, { type: 'bearer' });
  }

  function post(
    path: string,
    body: object,
    token = owner.accessToken,
    key = randomUUID(),
  ) {
    return request(app.getHttpServer())
      .post(path)
      .auth(token, { type: 'bearer' })
      .set('Idempotency-Key', key)
      .send(body);
  }

  async function fixture() {
    const created = await post('/groups', { name: 'Core Dinner' }).expect(201);
    const group: GroupResponseDto = created.body;
    groupIds.push(group.id);
    const base = `/groups/${group.id}`;
    const added = await post(`${base}/participants`, { name: 'Demo A' }).expect(
      201,
    );
    const payer: ParticipantResponseDto = added.body;
    const sent = await post(`${base}/invitations`, {
      email: member.user.email,
    }).expect(201);
    const invitation: OwnerInvitationResponseDto = sent.body;
    const accepted = await post(
      `/invitations/${invitation.id}/accept`,
      { name: 'Demo B' },
      member.accessToken,
    ).expect(200);
    const joined: AcceptedInvitationResponseDto = accepted.body;
    return { base, group, payer, debtor: joined.participant };
  }

  function billBody(
    payerId: string,
    participantIds: string[],
    totalCents = 101,
  ) {
    return {
      description: 'Synthetic dinner',
      billDate: '2026-12-02',
      totalCents,
      payerId,
      participantIds,
    };
  }

  it('saves bills once, preserves direct debts, settles partially/fully, and shares the resulting snapshot', async () => {
    const { base, group, payer, debtor } = await fixture();
    const extra = await post(`${base}/participants`, { name: 'Demo C' }).expect(
      201,
    );
    const third: ParticipantResponseDto = extra.body;
    const body = billBody(payer.id, [third.id, debtor.id]);
    const key = randomUUID();
    const [first, retry] = await Promise.all([
      post(`${base}/bills`, body, member.accessToken, key).expect(201),
      post(`${base}/bills`, body, member.accessToken, key).expect(201),
    ]);
    const bill: BillResponseDto = first.body;
    expect(retry.body.id).toBe(bill.id);
    expect(bill.shares.map((share) => share.amountCents)).toEqual([51, 50]);
    expect(bill.shares.map((share) => share.participant.id)).toEqual([
      debtor.id,
      third.id,
    ]);
    expect(await prisma.bill.count({ where: { groupId: group.id } })).toBe(1);
    expect(await prisma.billShare.count({ where: { billId: bill.id } })).toBe(
      2,
    );
    expect(
      await prisma.idempotencyRequest.count({ where: { billId: bill.id } }),
    ).toBe(1);
    expect(
      await prisma.notification.findMany({
        where: { billId: bill.id },
        select: { recipientId: true },
      }),
    ).toEqual([{ recipientId: owner.user.id }]);
    await get(`${base}/bills/${bill.id}`).expect(200).expect(bill);
    await post(
      `${base}/bills`,
      { ...body, totalCents: 102 },
      member.accessToken,
      key,
    ).expect(409);

    await post(`${base}/bills`, billBody(payer.id, [debtor.id], 100)).expect(
      201,
    );
    await post(`${base}/bills`, billBody(debtor.id, [payer.id], 30)).expect(
      201,
    );
    const debts = async () => {
      const response = await get(`${base}/balances`).expect(200);
      const balances: BalanceResponseDto[] = response.body;
      return balances.map((debt) => [
        debt.fromParticipant.id,
        debt.toParticipant.id,
        debt.amountCents,
      ]);
    };
    expect(await debts()).toEqual([
      [payer.id, debtor.id, 30],
      [debtor.id, payer.id, 151],
      [third.id, payer.id, 50],
    ]);
    const payment = {
      fromParticipantId: debtor.id,
      toParticipantId: payer.id,
      amountCents: 51,
    };
    const paymentKey = randomUUID();
    const [paid, paymentRetry] = await Promise.all([
      post(
        `${base}/settlements`,
        payment,
        owner.accessToken,
        paymentKey,
      ).expect(201),
      post(
        `${base}/settlements`,
        payment,
        owner.accessToken,
        paymentKey,
      ).expect(201),
    ]);
    expect(paymentRetry.body.id).toBe(paid.body.id);
    expect(await debts()).toContainEqual([debtor.id, payer.id, 100]);
    await post(`${base}/settlements`, { ...payment, amountCents: 101 }).expect(
      400,
    );
    await post(
      `${base}/settlements`,
      { ...payment, amountCents: 1 },
      owner.accessToken,
      paymentKey,
    ).expect(409);
    expect(
      await prisma.settlement.count({ where: { groupId: group.id } }),
    ).toBe(1);
    await post(`${base}/settlements`, { ...payment, amountCents: 100 }).expect(
      201,
    );
    expect(await debts()).toEqual([
      [payer.id, debtor.id, 30],
      [third.id, payer.id, 50],
    ]);
    await get(`${base}/settlements`, member.accessToken)
      .expect(200)
      .expect((response) => expect(response.body).toHaveLength(2));
    const summary = await get(`${base}/summary`, member.accessToken)
      .expect(200)
      .expect('Cache-Control', 'no-store');
    expect(summary.body.groupId).toBe(group.id);
    expect(summary.body.text).toContain('Bills: 3\nTotal spending: HKD 2.31');
    expect(summary.body.text).toContain(
      'Recorded settlements: 2\nTotal recorded payments: HKD 1.51',
    );
    expect(summary.body.text).toContain(
      'Demo A (participant 1) owes Demo B (participant 2): HKD 0.30',
    );
    expect(summary.body.text).toContain(
      'Demo C (participant 3) owes Demo A (participant 1): HKD 0.50',
    );
    expect(summary.body.text).not.toContain(owner.user.email);
    expect(summary.body.text).not.toContain(member.user.email);
    await request(app.getHttpServer())
      .put(`${base}/bills/${bill.id}`)
      .auth(owner.accessToken, { type: 'bearer' })
      .send({ ...body, expectedVersion: bill.version })
      .expect(409);
    await request(app.getHttpServer())
      .delete(`${base}/bills/${bill.id}?expectedVersion=${bill.version}`)
      .auth(owner.accessToken, { type: 'bearer' })
      .expect(409);
  });

  it('rejects invalid writes, versions owner edits, and excludes soft-deleted bills everywhere', async () => {
    const { base, group, payer, debtor } = await fixture();
    const body = billBody(payer.id, [payer.id, debtor.id]);
    const key = randomUUID();
    const created = await post(
      `${base}/bills`,
      body,
      member.accessToken,
      key,
    ).expect(201);
    const bill: BillResponseDto = created.body;
    for (const invalid of [
      { ...body, totalCents: 0 },
      { ...body, totalCents: 1.5 },
      { ...body, participantIds: [] },
      { ...body, participantIds: [debtor.id, debtor.id] },
      { ...body, participantIds: [randomUUID()] },
    ]) {
      await post(`${base}/bills`, invalid).expect(400);
    }
    expect(await prisma.bill.count({ where: { groupId: group.id } })).toBe(1);
    expect(await prisma.billShare.count({ where: { groupId: group.id } })).toBe(
      2,
    );
    const updated = await request(app.getHttpServer())
      .put(`${base}/bills/${bill.id}`)
      .auth(owner.accessToken, { type: 'bearer' })
      .send({ ...body, totalCents: 103, expectedVersion: 1 })
      .expect(200);
    expect(updated.body.version).toBe(2);
    expect(
      updated.body.shares.map(
        (share: { amountCents: number }) => share.amountCents,
      ),
    ).toEqual([52, 51]);
    await request(app.getHttpServer())
      .put(`${base}/bills/${bill.id}`)
      .auth(owner.accessToken, { type: 'bearer' })
      .send({ ...body, expectedVersion: 1 })
      .expect(409);
    await get(`${base}/bills/${bill.id}`).expect(200).expect(updated.body);
    await request(app.getHttpServer())
      .delete(`${base}/bills/${bill.id}?expectedVersion=2`)
      .auth(owner.accessToken, { type: 'bearer' })
      .expect(204);
    await get(`${base}/bills`).expect(200).expect([]);
    await get(`${base}/bills/${bill.id}`).expect(404);
    await get(`${base}/balances`).expect(200).expect([]);
    await get(`${base}/summary`)
      .expect(200)
      .expect((response) =>
        expect(response.body.text).toContain(
          'Bills: 0\nTotal spending: HKD 0.00',
        ),
      );
    await post(`${base}/bills`, body, member.accessToken, key).expect(409);
    const retained = await prisma.bill.findUniqueOrThrow({
      where: { id: bill.id },
    });
    expect(retained.deletedAt).not.toBeNull();
  });

  it('enforces outsider/pending/archived access and owner-only financial changes', async () => {
    const { base, payer, debtor } = await fixture();
    const body = billBody(payer.id, [debtor.id]);
    const created = await post(`${base}/bills`, body).expect(201);
    const bill: BillResponseDto = created.body;
    const paths = [
      base,
      `${base}/bills`,
      `${base}/bills/${bill.id}`,
      `${base}/balances`,
      `${base}/settlements`,
      `${base}/summary`,
    ];
    await post(`${base}/invitations`, { email: other.user.email }).expect(201);
    for (const path of paths) {
      await get(path, other.accessToken).expect(404);
      await get(path, member.accessToken).expect(200);
    }
    await request(app.getHttpServer()).get(`${base}/summary`).expect(401);
    await post(`${base}/bills`, body, other.accessToken).expect(404);
    await request(app.getHttpServer())
      .put(`${base}/bills/${bill.id}`)
      .auth(member.accessToken, { type: 'bearer' })
      .send({ ...body, expectedVersion: 1 })
      .expect(404);
    await request(app.getHttpServer())
      .delete(`${base}/bills/${bill.id}?expectedVersion=1`)
      .auth(member.accessToken, { type: 'bearer' })
      .expect(404);
    await post(
      `${base}/settlements`,
      {
        fromParticipantId: debtor.id,
        toParticipantId: payer.id,
        amountCents: 1,
      },
      member.accessToken,
    ).expect(404);
    await request(app.getHttpServer())
      .patch(`${base}/participants/${debtor.id}/archive`)
      .auth(owner.accessToken, { type: 'bearer' })
      .expect(200);
    for (const path of paths) {
      await get(path, member.accessToken).expect(404);
    }
    await post(`${base}/bills`, body, member.accessToken).expect(404);
    await get(`${base}/summary`)
      .expect(200)
      .expect((response) =>
        expect(response.body.text).toContain('participant 2, archived'),
      );
  });

  afterAll(async () => {
    try {
      if (prisma) {
        const groupId = { in: groupIds };
        await prisma.notification.deleteMany({
          where: { recipientId: { in: accountIds } },
        });
        await prisma.idempotencyRequest.deleteMany({
          where: { ownerId: { in: accountIds } },
        });
        await prisma.billShare.deleteMany({ where: { groupId } });
        await prisma.settlement.deleteMany({ where: { groupId } });
        await prisma.bill.deleteMany({ where: { groupId } });
        await prisma.groupInvitation.deleteMany({ where: { groupId } });
        await prisma.group.updateMany({
          where: { id: groupId },
          data: { selfParticipantId: null },
        });
        await prisma.participant.deleteMany({ where: { groupId } });
        await prisma.group.deleteMany({ where: { id: groupId } });
        await prisma.account.deleteMany({
          where: { id: { in: accountIds } },
        });
      }
    } finally {
      if (app) await app.close();
    }
  });
});
