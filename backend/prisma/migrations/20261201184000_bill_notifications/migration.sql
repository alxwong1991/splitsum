ALTER TYPE "NotificationType" ADD VALUE 'BILL_CREATED';

ALTER TABLE "Notification"
    ALTER COLUMN "invitationId" DROP NOT NULL,
    ADD COLUMN "billId" UUID,
    ADD COLUMN "actorName" VARCHAR(80),
    ADD CONSTRAINT "Notification_resource_check" CHECK (
      ("invitationId" IS NOT NULL AND "billId" IS NULL AND "actorName" IS NULL
        AND "type"::text IN ('INVITATION_RECEIVED', 'INVITATION_ACCEPTED', 'INVITATION_DECLINED'))
      OR ("invitationId" IS NULL AND "billId" IS NOT NULL AND "actorName" IS NOT NULL
        AND "type"::text = 'BILL_CREATED')
    );

CREATE UNIQUE INDEX "Notification_billId_recipientId_type_key" ON "Notification"("billId", "recipientId", "type");
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_billId_fkey" FOREIGN KEY ("billId") REFERENCES "Bill"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
