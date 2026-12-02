# SplitSum

A Hong Kong-friendly mobile app for splitting bills, tracking balances, and
recording settlements. Built as a personal learning and portfolio project.

## Features

- Register, sign in, and manage a private account profile.
- Create groups, invite registered users, and manage participants.
- Record HKD bills with one payer and equal splits, including leftover cents.
- View bill history, direct balances, and partial/full manual settlements.
- Receive in-app notifications for invitations and new bills.
- Preview group summaries, share on iOS/Android, or copy the text.

The manual workflow is connected across backend and mobile. AI receipt entry is
planned, but not implemented.

## Tech Stack

| Area | Technologies |
| --- | --- |
| Mobile | Flutter, Dart |
| Backend | TypeScript, NestJS |
| Database | PostgreSQL 17, Prisma |
| API | REST / JSON, OpenAPI / Swagger |
| Local development | Podman Compose |
| Testing | Jest, Supertest, Flutter test |

## Architecture

The Flutter app communicates with one modular NestJS API. The API handles
authentication, access checks, financial calculations, and database writes.

```text
Flutter screens -> Feature state -> Feature API -> Shared HTTP client
                                                      |
                                                 REST / JSON
                                                      |
NestJS guard -> Controller -> Service -> Prisma -> PostgreSQL
```

- **Mobile:** feature modules own their screens, state, API calls, and models.
- **Backend:** feature modules contain controllers, services, and DTOs.
- **Database:** PostgreSQL stores application data; Prisma manages migrations
  and transactional writes. The mobile app never accesses the database directly.

### Project Structure

```text
backend/
  src/            # Feature modules and REST API
  prisma/         # Schema and migrations
  test/           # HTTP/database integration tests
mobile/
  lib/core/       # Networking, secure storage, and theme
  lib/features/   # Feature screens, state, APIs, and models
  lib/shared/     # Reusable UI
  test/           # Unit and widget tests
compose.yaml      # Local PostgreSQL
```

## Local Setup

### 1. Prerequisites

- Node.js 24.11+ and npm
- Flutter with Dart 3.13.7 or compatible (`flutter doctor -v`)
- Podman with a Compose provider
- Xcode for iOS, or Android SDK tooling for Android

### 2. Clone the repository

```bash
git clone https://github.com/alxwong1991/splitsum.git
cd splitsum
```

### 3. Configure environment files

Copy these templates to their local paths; do not overwrite existing files:

| Template | Local file |
| --- | --- |
| [.env.example](./.env.example) | `.env` |
| [backend/.env.example](./backend/.env.example) | `backend/.env` |
| [backend/.env.test.example](./backend/.env.test.example) | `backend/.env.test` |

Generate secrets with `openssl rand -hex 32`. Use the same database password in
root `POSTGRES_PASSWORD` and both backend `DATABASE_URL` values, and separate
`JWT_SECRET` values for development and tests. Never commit these local files.

### 4. Start PostgreSQL

From the project root, with the Podman machine running:

```bash
podman compose up -d postgres
```

The local database is `splitsum` on port `5433`, with user `splitsum` and the
password configured above. Tests use the separate `splitsum_test` database.

### 5. Run the backend

In a terminal:

```bash
cd backend
npm install
npm run db:deploy
npm run start:dev
```

The API runs at <http://localhost:3000>. `db:deploy` applies Prisma migrations;
`GET /health/ready` checks database connectivity.

Development API documentation is at <http://localhost:3000/docs>, with OpenAPI
JSON at <http://localhost:3000/docs-json>. To browse local data, run
`npx prisma studio --port 5555` from `backend/` and open <http://localhost:5555>.
Keep Studio local and avoid editing password hashes or financial records directly.

### 6. Run the mobile app

Start a simulator/emulator, then in another terminal:

```bash
cd mobile
flutter pub get
flutter devices
flutter run -d <device-id>
```

| Target | Backend URL |
| --- | --- |
| iOS simulator | `http://localhost:3000` (debug default) |
| Android emulator | `http://10.0.2.2:3000` |
| Physical phone | `http://<Mac-LAN-IP>:3000` on the same trusted network |

Set `API_BASE_URL` when using a different target:

```bash
flutter run -d <device-id> --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

For a Chrome development preview, restart the backend with
`CORS_ORIGIN=http://localhost:7357 npm run start:dev`, then run:

```bash
flutter run -d chrome --web-hostname=localhost --web-port=7357 \
  --dart-define=API_BASE_URL=http://localhost:3000
```

Profile/release builds need an explicit URL; release requires HTTPS.

## Try the App

1. Register or sign in, then create a group from **Groups**.
2. Under **People**, add/select your own name and invite another registered user.
   Invitees respond under **Activity > Invites**.
3. Add a bill under **Bills**, choosing the payer and participants sharing it.
4. Open **Balances** to review debts and record a manual settlement as the owner.
5. Use **Preview & share summary** to review and share/copy the group's snapshot.

The bottom tabs are **Groups**, **Activity**, and **Account**. Logout is available
from Account and each signed-in page's account menu. Notifications are refreshed
in-app, not sent by email or push; read notifications can be deleted individually.

## Tests

The focused core selection covers rounding, the manual workflow, access checks,
duplicate saves, bill edits/deletion, mobile validation/retries, and summaries.
Backend integration tests require local PostgreSQL and `backend/.env.test`:

```bash
cd backend
npm run db:test:deploy
npm test -- --runInBand --runTestsByPath src/bills/equal-split.spec.ts
npm run test:e2e -- --runTestsByPath test/manual-workflow.e2e-spec.ts
```

Mobile core tests, from a separate terminal at the project root:

```bash
cd mobile
flutter test --no-pub test/core_workflow_test.dart
flutter test --no-pub test/auth_session_test.dart \
  --plain-name 'registration -> private name -> sign out'
```

Database tests require `splitsum_test` and clean up only their own synthetic data.
Never point tests at production. This is not exhaustive coverage: native sharing,
full inbox/invitation lifecycles, races, and injected rollback need further checks.

Additional checks: `npm run lint`, `npx tsc --noEmit`, and `npm run build` in
`backend/`; `flutter analyze` in `mobile/`.

## Financial Rules

- Money uses **HKD integer cents**. Remainders follow immutable participant order;
  shares always sum to the bill total. A payer need not join the split.
- Balances are **direct debts** derived from bills and settlements, without
  offsetting opposite debts or rerouting them through others.
- Owners and active accepted members can read records and create bills. Only
  owners manage participants, edit/delete bills, and record settlements.
- Partial/full settlements reduce debt, not spending. Overpayments are rejected;
  settlements cannot currently be edited/deleted.
- Any settlement history **permanently locks bill editing/deletion** in the group.
  Bill deletion is otherwise soft, with version checks for edits/deletes.
- Archiving retains history and revokes linked-member access; restoring/rejoining
  archived participants is not supported.
- Bill/settlement retries reuse an idempotency key while the form remains open.
  Drafts are not persisted. After an interrupted save, check history before
  re-entering; group/participant creation is not retry-safe.

## Configuration and Security

Backend environment variables are documented in
[backend/.env.example](./backend/.env.example). Set strong secrets, appropriate
database credentials, and an exact `CORS_ORIGIN` for browser access. Local HTTP
servers are for trusted development environments, not production.

JWTs expire after 30 minutes. Native credentials use secure storage; web sessions
are memory-only. Sign-out removes the local token but does not revoke a copied
token before expiry. Refresh tokens and password recovery are not implemented.
Emails are unverified, and exact-email invitations can reveal account existence.

The app does not transfer money or verify payments. Shared text contains names
and amounts, can become stale, and cannot be revoked. There is no offline sync.
Production hardening and device-level validation remain before release.

Stop PostgreSQL with `podman compose stop postgres` to preserve local data.
**`down -v` deletes database volumes.** Changing an environment password does not
update the password in an existing database.
