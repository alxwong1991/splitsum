ALTER TABLE "Bill"
    ADD COLUMN "version" INTEGER NOT NULL DEFAULT 1,
    ADD COLUMN "deletedAt" TIMESTAMPTZ(3),
    ADD CONSTRAINT "Bill_version_check" CHECK ("version" > 0);
