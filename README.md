# SplitSum

A Hong Kong-friendly bill-splitting app built with **Flutter, NestJS, Prisma,
and PostgreSQL**. A personal portfolio project focused on a small, reliable manual
workflow before adding AI receipt entry.

## Current Features

- Authentication and private account profiles.
- Groups, registered-user invitations, and in-app notifications.
- HKD bills with one payer, equal splits, history, and owner editing/deletion.
- Direct balances and manually recorded partial/full settlements.
- Summary previews, native iOS/Android sharing, and copying.

Backend and mobile are connected. **33 focused core checks pass**, but native
sharing and broader edge cases still need validation. AI receipt scanning is
not implemented.

## Project Structure

```text
backend/src/      # NestJS feature modules and REST APIs
backend/prisma/   # PostgreSQL schema and migrations
backend/test/     # HTTP/database integration tests
mobile/lib/
  core/           # Networking, secure storage, and theme
  features/       # Feature APIs, models, state, and screens
  shared/         # Reusable UI
mobile/test/      # Unit and widget tests
compose.yaml      # Local PostgreSQL
```

One modular backend serves the app; no microservices or direct mobile database
access. NestJS owns validation and financial calculations.

## Local Setup

**Requirements:** Node.js 24.11+ and npm, Flutter (`flutter doctor -v`),
Podman with Compose, and Xcode/iOS tooling for the simulator.

### 1. Configure Environment Files

Copy these templates for a fresh checkout; **do not overwrite existing files**:

| Template | Local file |
| --- | --- |
| [.env.example](./.env.example) | `.env` |
| [backend/.env.example](./backend/.env.example) | `backend/.env` |
| [backend/.env.test.example](./backend/.env.test.example) | `backend/.env.test` |

Generate secrets with `openssl rand -hex 32`. Set the same database password in
root `POSTGRES_PASSWORD` and both backend `DATABASE_URL` values; use separate
`JWT_SECRET` values for development and tests. Never commit secrets.

Local PostgreSQL uses port **5433**, user `splitsum`, development database
`splitsum`, and isolated test database `splitsum_test`.

### 2. Start the Database and Backend

From the repository root:

```bash
podman machine list
# If needed: podman machine init / podman machine start
podman compose up -d postgres

cd backend
npm install
npm run db:deploy
npm run start:dev
```

On later runs, start PostgreSQL and use `npm run start:dev`.

| Resource | URL |
| --- | --- |
| API | http://localhost:3000 |
| Swagger / endpoint documentation | http://localhost:3000/docs |
| OpenAPI JSON / Postman import | http://localhost:3000/docs-json |
| Database readiness | http://localhost:3000/health/ready |

OpenAPI endpoints are development-only. For the full API contract, use Swagger
rather than a separate endpoint list in this README.

To browse development accounts/data, run `npx prisma studio --port 5555` from
`backend/`, then open http://localhost:5555. Studio uses `backend/.env`; keep it
local and avoid editing password hashes or financial records directly.

### 3. Run Flutter

Keep the backend running. Start an iPhone simulator in Xcode's Device Hub
(`open -a DeviceHub`), then in a second terminal:

```bash
cd mobile
flutter pub get
flutter devices
flutter run -d <device-id>
```

Choose the simulator's ID, not the `macos` target.

| Target | Development backend URL |
| --- | --- |
| iOS simulator | `http://localhost:3000` (debug default) |
| Android emulator | `http://10.0.2.2:3000` |
| Physical phone | `http://<Mac-LAN-IP>:3000` on the same trusted network |

Override the backend address when needed:

```bash
flutter run -d <device-id> --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

For Chrome, restart the backend with
`CORS_ORIGIN=http://localhost:7357 npm run start:dev`, then run:

```bash
flutter run -d chrome --web-hostname=localhost --web-port=7357 \
  --dart-define=API_BASE_URL=http://localhost:3000
```

Profile/release builds need an explicit backend URL; release requires HTTPS.
HTTP and these local servers are for trusted development environments only.

## Using the App

1. Register/sign in, then create a group from **Groups**.
2. Under **People**, add/select your own name and invite registered users.
   Invitees accept or decline in **Activity → Invites**.
3. Use **Bills** to record spending and view saved shares. The payer can be
   excluded from the split.
4. Open **Balances** to see who owes whom. Only the owner records settlements.
5. Choose **Preview & share summary** to review and share/copy a snapshot.
   Shared text contains participant names and amounts and cannot be revoked.

**Account** and each signed-in page's account menu provide logout.
Notifications are in-app only: refresh to fetch updates, with no email or push.
The inbox loads 20 at a time; users can delete individual read notifications.
There is no automatic expiry or total inbox cap. Deletion does not change bills
or invitations.

## Financial and Access Rules

- **HKD integer cents**, never floating-point money. Equal-split remainders go
  by immutable participant order; shares always sum to the total.
- **Direct debts**, derived from bills/shares/settlements. Opposite debts are
  not offset and debts are not rerouted through other participants.
- Owners and active accepted members can read group records and create bills.
  Only owners manage groups/participants, edit/delete bills, and record settlements.
- Settlements reduce existing debt, not spending. Overpayments are rejected.
  The app **does not transfer money or verify payments**.
- Any settlement history **permanently locks all bill editing/deletion** in
  that group. Settlements cannot currently be edited/deleted.
- Bills are soft-deleted. Edits/deletes use version checks; deleted bills are
  excluded from history, balances, and summaries.
- Bill/settlement creation uses `Idempotency-Key` to prevent duplicate retries.
  Uncertain mobile saves retain the original request/key while the form is open.
  Drafts/keys are not persisted: check history before re-entering after leaving.
- Group/participant creation is not retry-safe; after a timeout, wait and check
  the latest data before retrying.
- Archiving retains financial history and revokes a linked member's access.
  Rejoining/restoring archived participants is not supported.
- Each bill/payment supports **HKD 0.01–21,474,836.47**. Larger accumulated debts
  can be settled through multiple payments.

## Core Checks

Run only the focused selection:

```bash
# From backend/
npm run db:test:deploy
npm test -- --runInBand --runTestsByPath src/bills/equal-split.spec.ts
npm run test:e2e -- --runTestsByPath test/manual-workflow.e2e-spec.ts

# From mobile/
flutter test --no-pub test/core_workflow_test.dart
flutter test --no-pub test/auth_session_test.dart \
  --plain-name 'registration -> private name -> sign out'
```

The **33 checks** cover split rounding, the manual bill/settlement workflow,
permissions, duplicate saves, edits/deletion, mobile validation/retries, and
summary generation/preview. Database tests require `splitsum_test` and clean up
only their own synthetic records; never point tests at production.

Broader suites remain available but were not run in this pass. Native sharing,
full notification/invitation lifecycles, exhaustive races, and injected
mid-write rollback remain outside this coverage.

Additional checks: `npm run lint`, `npx tsc --noEmit`, and `npm run build` in
`backend/`; `flutter analyze` in `mobile/`.

## Limitations and Next Steps

- **Not production-ready:** emails are unverified, and exact-email invitations
  can reveal account existence despite rate limiting.
- JWTs expire after 30 minutes. No refresh tokens, password recovery, or remote
  token revocation. Native credentials use secure storage; web sessions are
  memory-only. Account display names are private.
- No payment processing, currency conversion, offline sync, or public share links.
- **Next:** device-level checks and Stage 1 polish, then AI receipt-total
  extraction with user review and manual fallback.

To stop locally, quit Flutter with `q`, the backend/Studio with `Ctrl+C`, and run
`podman compose stop postgres`. This preserves data; **`down -v` deletes volumes**.
Changing an environment password does not update an existing database password.
