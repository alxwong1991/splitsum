# SplitSum

A Hong Kong-friendly mobile app for splitting shared expenses, built as a
**personal portfolio and learning project**. The goal is a small, tested manual
bill workflow before introducing AI-assisted receipt entry.

**Early development:** authentication, group/participant management, registered-user
invitations, in-app notifications, and manual HKD bill entry/history/details/editing/
deletion, balances, and manual settlements connect the mobile app to the backend.
Plain-text summaries connect the backend to mobile preview, native iOS/Android
sharing, and copying. The core manual workflow has focused automated coverage;
native sharing and broader edge cases still need validation.
Receipt scanning is not implemented.

## Tech Stack

| Area | Technologies |
| --- | --- |
| Mobile | Flutter, Dart, Material 3, light/dark themes |
| Backend | NestJS, TypeScript, REST APIs, OpenAPI |
| Database | PostgreSQL 17, Prisma ORM |
| Local development | Podman Compose, npm, Xcode Device Hub |
| Testing | Jest, Supertest, Flutter tests and analyzer |

## Architecture

One feature-organized backend serves the Flutter app. No microservices or direct
mobile database connections.

```text
Flutter UI → State → Feature API → Shared HTTP client
                                      ↓ REST / JSON
NestJS controller → Service → Prisma → PostgreSQL
```

- **Flutter:** screens render UI; state handles loading and actions; feature APIs
  call the backend through shared networking.
- **NestJS:** controllers expose routes, DTOs validate requests, guards enforce
  authentication, and services own application rules.
- **PostgreSQL:** stores accounts, groups, and backend financial records. Prisma migrations
  track schema changes. NestJS remains authoritative for money calculations.

### Project Structure

```text
backend/
  src/          # Feature modules: auth, groups, bills, balances, settlements, etc.
  prisma/       # Database schema and versioned migrations
  test/         # HTTP/database integration tests
mobile/
  lib/
    core/       # Shared API client, secure storage, theme
    features/   # Feature data, models, state, screens, widgets as needed
    shared/     # Reusable UI widgets
  test/         # API, session, and widget tests
compose.yaml    # Local PostgreSQL
```

## Local Setup

### 1. Prerequisites

- Node.js 24.11+ LTS and npm (also tested with Node 26).
- Flutter SDK; run `flutter doctor -v` to check platform tooling.
- Podman with a Compose provider.
- For iOS on macOS: full Xcode and an iOS runtime; CocoaPods if Flutter requests it.

### 2. Clone and Configure

Clone the repository and enter it:

```bash
git clone https://github.com/alxwong1991/splitsum.git
cd splitsum
```

For a fresh checkout, copy these templates. **Do not overwrite existing files.**

| Template | Local file |
| --- | --- |
| [.env.example](./.env.example) | `.env` |
| [backend/.env.example](./backend/.env.example) | `backend/.env` |
| [backend/.env.test.example](./backend/.env.test.example) | `backend/.env.test` |

Use `openssl rand -hex 32` to generate a local database password. Set it in root
`POSTGRES_PASSWORD` and both backend `DATABASE_URL` values. Generate separate
random `JWT_SECRET` keys for development and tests. Never commit secrets.

PostgreSQL uses port **5433**, user `splitsum`, development database `splitsum`,
and test database `splitsum_test`. Both databases share one container; HireFlow's
port 5432 is unaffected.

### 3. Start PostgreSQL

From the repository root:

```bash
podman machine list
# Only if no machine exists: podman machine init
# Only if the machine is stopped: podman machine start
podman compose up -d postgres
```

## Run the Backend

From the repository root:

```bash
cd backend
npm install
npm run db:deploy
npm run db:test:deploy
npm run start:dev
```

Keep this terminal running. Dependency installation and migration deployment
are setup steps; on later runs, start the database and use `npm run start:dev`.

| Resource | Local URL |
| --- | --- |
| API | `http://localhost:3000` |
| Swagger UI | `http://localhost:3000/docs` |
| OpenAPI import for Postman | `http://localhost:3000/docs-json` |
| Database readiness | `http://localhost:3000/health/ready` |

OpenAPI endpoints are development-only.

### View the Database

Prisma Studio provides a local browser interface, similar to Adminer. With
PostgreSQL running, open a separate terminal from the project root:

```bash
cd backend
npx prisma studio --port 5555
```

Open [http://localhost:5555](http://localhost:5555) and select **Account** to
view registered users. Studio uses `DATABASE_URL` from `backend/.env`, normally
the development database (`splitsum`), not `splitsum_test`.

Studio can edit data, so use care and keep it local. Passwords are stored as
hashes; don't edit or share them. Press `Ctrl+C` in the Studio terminal to stop it.
If you see a Prisma version error, ensure the CLI and client versions in
`backend/package.json` match, then run `npm install` in `backend/`.

## Run the Mobile App

### iOS on macOS

For **Xcode 27 / iOS 27**, open Device Hub from the terminal:

```bash
open -a DeviceHub
```

Or choose **Xcode > Open Developer Tool > Device Hub**. Select and start an
iPhone simulator; use **+** to add one if necessary.
See Apple's [Device Hub guide](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub).

Keep the backend running. In a second terminal, from the repository root:

```bash
cd mobile
flutter pub get
flutter devices
# Replace <device-id> with the running iPhone simulator's ID:
flutter run -d <device-id>
```

Choose the iPhone device ID, not the `macos` target. Debug builds default to
`http://localhost:3000`, which reaches your Mac from the iOS simulator.
Restart Flutter after changing the backend address.

### Other Targets

| Target | Development backend URL |
| --- | --- |
| iOS simulator | `http://localhost:3000` |
| Android emulator | `http://10.0.2.2:3000` |
| Physical phone | `http://<Mac-LAN-IP>:3000` on the same trusted network |

For Android or a physical phone, override the default with its URL above:

```bash
flutter run -d <device-id> --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Use your Mac's LAN address instead of `10.0.2.2` for a physical phone.
For Chrome, stop the existing backend and restart it from `backend/` with:

```bash
CORS_ORIGIN=http://localhost:7357 npm run start:dev
```

Then, from `mobile/`:

```bash
flutter run -d chrome --web-hostname=localhost --web-port=7357 \
  --dart-define=API_BASE_URL=http://localhost:3000
```

HTTP is for local development only; profile and release builds have no default
URL. Supply `--dart-define=API_BASE_URL=https://your-backend.example` for release;
release API configuration requires HTTPS.
Do not expose the development server to the public internet.

## Try the App

1. Register with a synthetic email and an **8-128 character** password.
2. Open **Account** to save a private display name, sign out, and sign in again.
3. Try incorrect credentials to see the error state.
4. Sign-in opens the **Groups** tab. Create a group, or open an existing group.
   In a group you own, choose **People → Invite people / sent invitations**
   to invite a registered email or rename the group from **People**.
   Use **Add your name**, then tap your participant to identify yourself; existing
   unlinked names can still be renamed or archived.
5. On another signed-in account, open the **Activity** bottom tab.
   Accept under **Invites**, choosing a group-specific name, or decline. Returning
   to groups refreshes the list. Joined members can add and view bills; group
   management and bill editing/deletion remain owner-only.
6. The owner can refresh their notification inbox to see the response. Read
   notifications separately from answering invitations. Refresh or reopen the
   inbox for new updates; there is no phone push.
7. Groups open directly on **Bills**, with **Balances** and **People** alongside it. Owners and active members can save a
   bill with one payer and selected equal-share participants, then view exact
   backend-calculated shares. Other active accounts receive an in-app notification.
8. Owners can edit/delete from bill details before the group has any settlement
   history. Demo buttons, synthetic sample groups/bills, and draft-only pages
   have been removed. All bill screens now use authenticated backend APIs.
9. From any group tab, choose **Preview & share summary**. Review the backend
   snapshot, then choose **Share summary** on iOS/Android or **Copy summary**.
   The copied/shared text contains group-visible names and financial amounts.

The bottom tabs provide direct access to **Groups**, **Activity**, and **Account**.
Activity shows an unread badge. Every signed-in page also has an account menu
with account access and sign-out, so logout does not require backing out through
the group and bill screens. Account places sign-out above the profile form.
Sign-out asks for confirmation and warns about unsaved changes; navigation and
account shortcuts are disabled during writes. Bill form leave/retry protections
remain in place. The bottom tabs appear on the main screens, not inside bill
forms and details.

Postman endpoints:

| Method | Path | Input / authentication |
| --- | --- | --- |
| POST | `/auth/register` | JSON `email`, `password` |
| POST | `/auth/login` | Same JSON; returns `accessToken` |
| GET | `/users/me` | Authorization: Bearer Token |
| PATCH | `/users/me` | Bearer token; `{"displayName":"Alex"}` |

Account display names are private. Group participant names are visible to the
group owner and accepted members, trimmed, and 1-80 characters.

### Groups and Participants API

These backend endpoints require a bearer token. Owners manage the group;
accepted members can read it and add bills. The mobile app shows role-aware
controls: only owners can rename groups, manage participants, send/cancel
invitations, edit/delete bills, or record settlements.

| Method | Path | JSON body |
| --- | --- | --- |
| POST | `/groups` | `{"name":"Friday Dinner"}` |
| GET | `/groups` | — |
| GET | `/groups/{groupId}` | — |
| PATCH | `/groups/{groupId}` | `{"name":"Dinner"}` |
| POST | `/groups/{groupId}/participants` | `{"name":"Alex"}` |
| PATCH | `/groups/{groupId}/participants/{participantId}` | `{"name":"Alex Wong"}` |
| PATCH | `/groups/{groupId}/participants/{participantId}/archive` | — |
| PUT | `/groups/{groupId}/self` | `{"participantId":"<participant-uuid>"}` or `{"participantId":null}` |

Group and participant names are trimmed and must be 1-80 characters; duplicate
names are allowed. Group details include active and archived participants in
stable creation order. Archiving is permanent for now and clears the self
selection when applicable; archived participants cannot be renamed or selected
as self. Archiving an account-linked participant revokes group access but retains
their financial history; rejoining is not supported yet. A joined member chooses
their own group name on acceptance, and the owner cannot rename that participant.
Group deletion is deferred. Inaccessible groups and participants return 404.

The manual participant endpoint remains for compatibility and the owner's
**Add your name** flow; it is not an invitation. Other people join through
invitations in the live mobile UI. Existing named participants and their financial
history are not automatically linked to registered accounts.

Creation requests are not yet retry-safe: after a timeout, check the group list
or details before retrying to avoid duplicate groups or participants. The app
requires a refresh after an uncertain write before allowing another change.
An earlier request may still be processing, so wait and check again before
retrying if its result is not yet visible.

### Registered-User Invitations API

The owner enters the exact email of an existing account. Invitations are shown
in the recipient's in-app inbox; no email or push notification is sent. The
recipient accepts with a group-specific name or declines. Accepting creates a
new linked participant and does not transfer existing participants' debts.

| Method | Path | Purpose |
| --- | --- | --- |
| POST | `/groups/{groupId}/invitations` | Owner invites using `{"email":"friend@example.invalid"}` |
| GET | `/groups/{groupId}/invitations` | Owner lists sent invitations and statuses |
| PATCH | `/groups/{groupId}/invitations/{invitationId}/cancel` | Owner cancels a pending invitation |
| GET | `/invitations` | Recipient lists pending invitations |
| POST | `/invitations/{invitationId}/accept` | Recipient joins using `{"name":"Sam"}` |
| POST | `/invitations/{invitationId}/decline` | Recipient declines |

Pending invitations do not expire automatically. Sending a duplicate pending
invitation returns the existing one; cancelled or declined invitations can be
sent again. A group can have only one participant per registered account.

Accepted members can read the group, participants, all bills, balances, and
settlements, and can create new bills. Only the owner can manage the group,
edit/delete bills (including member-created bills), or record settlements.
Group responses include `role`
(`owner` or `member`), the viewer's `selfParticipantId`, and
`hasEverHadSettlement` so the mobile UI can explain the permanent edit/delete lock.

**Important:** Email addresses are not verified. An account email does not prove
the person owns that address, and the invitation endpoint can reveal whether an
email is registered despite its basic rate limit. Do not rely on this for
sensitive data or public deployment. Core tests cover invitation acceptance,
member permissions, pending-account exclusion, and archive revocation; broader
invitation scenarios remain untested. Mobile role controls are not an authorization
boundary; the backend enforces access on every protected request.

### In-App Notifications API

After starting the local database, apply the additive migration before running
the updated backend:

```bash
cd backend
npm run db:deploy
```

New invitations create an `INVITATION_RECEIVED` notification for the invitee.
Accepting or declining creates an `INVITATION_ACCEPTED` or `INVITATION_DECLINED`
notification for the group owner, identifying the invited account by email.
Notifications are persisted in PostgreSQL in the same transaction as the
invitation change; retrying the same action does not create duplicates.

New bills also create `BILL_CREATED` notifications for the group owner and every
active account-linked member except the recorder, regardless of who paid or was
included in the split. Pending invitees, archived members, and unlinked named
participants do not receive them. Bill creation, equal shares, retry records and
notification fan-out commit together; replaying a creation request does not
send another notification.

Bill notifications identify the recorder using their group-specific name at
creation, not their private account display name/email. An owner with no self
participant is labelled `Group owner`. Notifications describe a historical
creation event; editing or deleting a bill does not generate another notification
or remove the original. No bill amounts/descriptions are exposed through this
notification; **View group bills** still requires current group access.

All endpoints require a bearer token and only expose the current account's inbox:

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/notifications?limit=20&before=<notification-uuid>` | Newest-first page; omit `before` for the first page |
| GET | `/notifications/unread-count` | Return `{"count":3}` |
| PATCH | `/notifications/{notificationId}/read` | Mark one notification read; repeated calls preserve the original read time |
| DELETE | `/notifications/{notificationId}` | Permanently delete one read notification from your inbox; returns 204 |

Listing returns `{"items":[...],"nextCursor":null}`. Pass a non-null
`nextCursor` as `before` to fetch the next page. The default limit is 20 and the
maximum is 100. Notifications include group ID/name, type, creation time, and
nullable `readAt`. Invitation notifications include the invitation ID and current
invitation status; bill notifications instead include `billId` and `actorName`,
with null invitation fields. Only owner
response notifications expose `inviteeEmail`; incoming invitation notifications
do not expose the owner's email or private display name.

Use the existing invitation accept/decline endpoints with the notification's
`invitationId`; accepting still requires a group-specific name. Reading a
notification does not accept or decline it, and responding does not mark it read.
Always use the current invitation status to decide whether to show actions:
cancelled or already answered invitations remain in notification history.
Historical notifications do not grant group access.

Only read notifications can be deleted (unread ones return 409). Notifications
belonging to another account, missing notifications, and repeated deletions return
404. Deleting a notification does not change its invitation, bill, or anyone else's
inbox, and does not change the unread count. Mobile shows **Delete notification**
on read cards with confirmation, then refreshes the inbox from its first page.
Pending invitations remain under **Invites**, even if their notification is deleted.
If another device deletes a pagination cursor, refresh the inbox after the 404
to start pagination again.

This is REST-based in-app delivery only: clients must fetch/refresh the inbox.
There is no push, email, WebSocket, cancellation notification, or notification
automatic expiry or bulk deletion. Existing invitations are not backfilled; pending ones remain
available through `GET /invitations`. Notification behavior has not been tested.

The signed-in **Activity** bottom tab contains notifications and invitations,
with an unread badge on the navigation bar, history, an unread filter for loaded pages,
and **Load older notifications** pagination. The **Invites** tab loads pending
invitations independently of notification history, including older invitations
created before notifications were introduced. Acceptance/decline and mark-as-read
use the authenticated backend APIs. Owners manage outgoing invitations from
each real group, not a fixed sample group.

Inbox screens refresh on entry, manual refresh, and app resume. Writes show
loading/errors and require refresh after an uncertain result or conflict.
No tests were added or run for the mobile integration.

### Bills API

These endpoints require a bearer token. Owners and active accepted members can
create/read bills. Only the owner edits/deletes any bill, including bills entered
by members. Create participants first; their IDs are returned in group details.
The recorder need not be the payer or be included in the split. Creation retry
keys are scoped to the recording account, so different accounts may use the same
key without sharing a request.

| Method | Path | Purpose |
| --- | --- | --- |
| POST | `/groups/{groupId}/bills` | Save an equally split HKD bill |
| GET | `/groups/{groupId}/bills` | List bill history, newest bill date first |
| GET | `/groups/{groupId}/bills/{billId}` | View a bill and its shares |
| PUT | `/groups/{groupId}/bills/{billId}` | Owner replaces a bill using all bill fields plus `expectedVersion` |
| DELETE | `/groups/{groupId}/bills/{billId}?expectedVersion=1` | Owner soft-deletes a bill |

For `POST`, set `Content-Type: application/json` and a unique
`Idempotency-Key` header, for example `dinner-2026-11-24-1`. The key must be
1-128 letters, digits, or `.`, `_`, `:`, `-`. Example body:

```json
{
  "description": "Dinner",
  "billDate": "2026-11-24",
  "totalCents": 10000,
  "payerId": "<payer-uuid>",
  "participantIds": ["<participant-uuid>", "<another-participant-uuid>"]
}
```

Replace the placeholders with active participants from the same group. The
payer does not have to be included in the split. NestJS saves cents and
calculates shares in participant creation order. Retrying the same request with
the same key returns the existing bill; reusing that key for different input
returns 409. Use a new key for each new bill. Names in history reflect current
participant names, including archived participants.

### Bill Editing and Deletion

Only the group owner can edit or delete bills. **Once any settlement has ever
existed in a group, all bill edits and deletions in that group return 409**,
including description/date-only edits. New bills may still be added. Removing
a settlement in the future must not unlock existing history.

`PUT` requires the full creation body above plus `expectedVersion`, taken from
the latest bill response's `version` (initially 1). The backend validates the
date, participants, integer-cent amount, and recalculates shares in one database
transaction. Existing archived participants may remain in their current payer
or split roles, but cannot be newly added to the split or selected as a new
payer. The payer can still be excluded from the split.

A successful edit increments `version`. An edit or deletion with a stale version
returns 409 rather than overwriting a newer edit. After a timeout, fetch the bill
to check whether the edit succeeded; retrying a successful edit with the old
version returns 409. Do not retry with a newer version without reviewing the
latest bill. Editing does not create another expense or accept an
`Idempotency-Key`; it uses version checking instead.

`DELETE` requires `expectedVersion` as a query parameter and returns 204. It
retains the bill, its shares and creation retry record in PostgreSQL, but excludes
it from bill lists, details and balances. Deleted bill details return 404.
Repeating deletion of that same bill as its owner returns 204 without another
change, even if a settlement was recorded after the original deletion. There
is no restore endpoint. Retrying the original creation key for a deleted bill
returns 409 and never recreates it; for an edited bill it returns the current
bill, without restoring the original values.

Bill edits/deletions and settlement recording use the same group lock. Reads
of bills and shares use a consistent snapshot so an edit cannot expose a
partially recalculated split. Apply migrations with `cd backend` then
`npm run db:deploy` before running the updated backend. Core database tests cover
versioned edits, soft deletion, deleted-bill retries, and settlement locks.
Mobile editing/deletion uses these endpoints, including
version checks and settlement-lock controls.

### Mobile Bill Workflow

Open **Groups → a group** to see **Bills**, or switch to **People** to manage
participants without opening another group page. History and details come
from the backend. Owners can create, edit, and delete; active accepted members
can create and read bills, but cannot edit/delete even their own submissions.
The form uses participant IDs, distinguishes duplicate names
by participant order, starts on today's date, and converts HKD decimal input
directly into integer cents without floating-point arithmetic. Exact shares and
rounding come from the saved server response, not a local preview.

After an uncertain creation result, the form freezes its inputs and offers
**Retry same save** with the same payload and `Idempotency-Key`. Leaving warns
that the bill may already exist; check history before re-entering it. Form data
and retry keys are in memory only, not a persistent draft or offline-sync queue.
After a stale/uncertain edit or deletion, refresh and review the current record
before another change. Reloading a form asks before discarding unsaved changes.

The demo navigation, prototype data, sample details and preview-only draft
pages have been removed. Obsolete demo-only widget checks/navigation assertions
were removed alongside them. A focused mobile workflow test now covers error
recovery, bill form validation, payer exclusion, saved shares, and summary preview.
Balances, settlements, and summary preview/sharing are connected to mobile.

### Mobile UI Organization

The signed-in app shell owns the group-list and inbox controllers and refreshes
them on tab selection or app resume. Tab state is retained while moving between
Groups, Activity, and Account. Each group workspace owns its bill, participant,
and settlement controllers; bill history, people management, and balances are
separate widgets.
Forms and bill details reuse the existing controllers and authenticated API layer.
The old managed-group and standalone bills wrapper screens have been removed,
and shared request/loading/error UI now lives with the other shared widgets.
No navigation tests were added or run for this redesign; existing auth navigation
expectations were adjusted for the Groups landing tab and sign-out confirmation.

### Balances and Settlements API

Owners can record settlements; owners and accepted members can read balances
and settlements:

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/groups/{groupId}/balances` | List outstanding direct debts in HKD cents |
| GET | `/groups/{groupId}/settlements` | List manually recorded settlements |
| POST | `/groups/{groupId}/settlements` | Record a payment made outside the app |

For `POST`, provide a unique `Idempotency-Key` header using the same rules as
bill creation, plus this JSON body:

```json
{
  "fromParticipantId": "<person-who-owes-uuid>",
  "toParticipantId": "<person-owed-uuid>",
  "amountCents": 5000
}
```

Only the debt from the payer to the recipient is reduced; opposite debts are
not offset. Partial and full settlements are allowed, but overpayments and
payments to the same person are rejected. Archived participants can settle
existing debts. A retry with the same key and payload returns the existing
settlement; different input with that key returns 409. Editing or deleting
settlements is deferred. Once a settlement has existed, the group is permanently
marked for the bill editing/deletion lock.

These APIs record payments; they do not transfer money or verify payment.
Focused PostgreSQL-backed tests cover the core group/bill/settlement workflow,
direct debts, retries, overpayments, edits/deletion, and access boundaries.
This is not exhaustive financial or concurrency coverage.

### Mobile Balances and Settlements

Open **Groups → a group → Balances** to view outstanding direct debts and
settlement history from the backend. Owners and active accepted members can read
both. Debts are shown separately in each direction without netting or rerouting,
including debts involving archived participants. Participant order labels
distinguish duplicate names, and the current user's participant is marked.

Only the owner sees **Record settlement** on each debt. The form fixes the
paying/receiving participants to that debt and accepts a partial payment or the
full outstanding amount. It converts decimal HKD input directly to integer cents,
rejects invalid amounts/overpayments locally, and leaves authoritative validation
to NestJS. Each payment is limited to HKD 21,474,836.47; larger accumulated debts
can be settled through multiple payments. The form warns that payments happen
outside the app, settlements cannot be edited/deleted, and the first settlement
permanently locks bill edits/deletions.

Saving disables navigation/account shortcuts and prevents duplicate submissions.
After an uncertain response, inputs freeze and **Retry same save** retains the
original amount, participants, and `Idempotency-Key`, including if a later retry
fails. Returning to balances or resuming the group screen refreshes server data;
after recording, bill permissions are refreshed too. Rejected stale amounts
require returning to refresh/review the debt. Leaving a form asks for confirmation;
if a save was uncertain, check history before re-entering it. Form data/retry keys
are memory-only and are lost on leaving, logout, or app termination.

Loading, empty, access, and API error states are shown explicitly. Balance/history
reads use separate API requests, so another user's concurrent bill may require
refreshing; the backend rechecks the direct debt transactionally when recording.
Focused mobile tests cover integer-cent input and settlement retry/duplicate-save
protection. The settlement form still needs device-level validation.

### Share Summaries API

`GET /groups/{groupId}/summary` requires a bearer token. The owner and active
accepted members can generate a summary; pending invitees, archived members,
and unrelated accounts cannot. An inaccessible or missing group returns 404;
an invalid UUID returns 400. Responses use `Cache-Control: no-store`.

The JSON response contains `groupId`, `currency` (`HKD`), an ISO UTC
`generatedAt` timestamp, and `text` for mobile preview/sharing:

```text
SplitSum - Friday Dinner
Generated at: 2026-12-02T13:00:00.000Z (UTC)
Currency: HKD
Bills: 1
Total spending: HKD 300.00
Recorded settlements: 1
Total recorded payments: HKD 50.00

Outstanding direct debts:
Demo B (participant 2) owes Demo A (participant 1): HKD 100.00

Direct debts are not offset or rerouted.
Recorded payments reduce debts, not total spending.
Settlements are manually recorded. SplitSum does not transfer money or verify payments.
```

Generation is read-only and uses one repeatable-read transaction for group access,
bill totals, settlement totals, and the existing direct-balance calculation.
Deleted bills are excluded; settlement amounts do not reduce total spending.
Archived participants' outstanding debts remain visible and are labelled.
Immutable participant-order labels distinguish duplicate names; whitespace in
group/participant names is collapsed to keep each label on one line. Empty groups
show zero totals and no outstanding debts. Amounts use integer-cent aggregates and
integer formatting; an aggregate outside the safe integer range returns an
explicit server error rather than a rounded amount.

Summaries expose only group-visible names and financial figures, not account
emails, private display names, tokens, or invitation details. The backend adds no
public links, stored summaries, automatic sending, dependencies, or database
migrations. Once text is shared outside the app, access cannot be revoked;
it is a dated snapshot and may become stale. Core database tests verify summary
amounts after settlements, deleted-bill exclusion, archived labels, and access.

### Mobile Summary Preview and Sharing

Open **Groups → a group → Preview & share summary** from Bills, Balances, or People.
The screen fetches the authenticated summary endpoint and validates its group ID,
HKD currency, UTC timestamp, and non-empty text. It shows selectable, read-only
backend text without rebuilding totals or debts locally. Sharing/copying uses the
exact preview, including its generated-at timestamp. Owners and active accepted
members have the same read access; the backend remains authoritative.

**Share summary** opens the native iOS/Android share sheet after review; no content
is sent automatically. `share_plus` supplies the platform integration instead of
custom native channels. iPad sharing anchors the popover to the share button.
No files, receipt images, public links, or draft records are generated.
**Copy summary** explicitly writes the preview to the system clipboard and is
also available on web/desktop, where this UI does not invoke native sharing.
Clipboard content may remain outside the app after logout.

The preview warns that names/amounts are sensitive, sharing cannot be revoked,
and snapshots can become outdated. It refreshes on entry, manual refresh, and
app resume when a share/copy action is not active. Loading or refresh failure
removes the previous preview and disables sharing/copying rather than offering
stale data after an access/network error. Platform errors are shown with a manual
copy option; a dismissed share sheet is not an error and does not imply delivery.
Sharing/copying blocks repeat taps, navigation, and account shortcuts while active.
A platform share result is not proof of delivery or payment.

A focused widget test covers loading the backend summary preview from a group.
Device share-sheet behavior, cancellation, clipboard permissions, and broader
end-to-end flows still require validation before treating Stage 1 as complete.

<details>
<summary>Authentication and security notes</summary>

Passwords use Argon2id; longer unique passphrases are still recommended.
The 8-character minimum is a learning-project choice, not a production-security
claim. JWTs expire after 30 minutes, without refresh tokens, password recovery,
or email verification. Native tokens use secure storage; Chrome uses memory only
and loses its session on reload. Sign-out deletes the local token, but copied
tokens remain valid until expiry. Auth endpoints have basic IP rate limits.

</details>

## Tests

### Minimal Core Checks

Run the small core selection without the broader suites:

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

Backend integration tests require migrated `splitsum_test` and refuse other
database names. Use synthetic data; never run tests against production.
The core suite cleans up only its own synthetic accounts/groups; no database
reset or development-data deletion is needed. It overrides rate limiting, not
authentication, permissions, validation, or persistence.

This selection passes **33 checks**: 25 existing split cases, 3 database-backed
workflow scenarios, 4 mobile core tests, and 1 existing auth widget smoke test.
It covers registration/login, group creation/invitation acceptance, bill
persistence/shares/history, payer exclusion, direct balances across bills,
partial/full settlements, overpayment rejection, concurrent identical retries,
owner/member access, invalid inputs, stale edits, soft deletion, settlement
locks, and summary generation/preview. It also guards bill and settlement retry
keys/payloads through an uncertain result followed by a failed retry, and
prevents duplicate in-flight/completed submissions on mobile.

The retry tests exposed and fixed a bill creation bug that discarded the pending
payload/key after a subsequent definite failure, allowing a later save to use a
new key. Jest was upgraded to 30 to load the installed NestJS 12 ESM dependencies
from the existing CommonJS test setup; the application module format is unchanged.
Use the documented Node.js 24.11+ runtime for this mixed-module support.

Broader suites remain available with `npm test -- --runInBand`,
`npm run test:e2e`, and `flutter test`, but were not run as part of this minimal
pass. Not covered here: device/native sharing, full invitation/inbox lifecycles,
visual/accessibility matrices, exhaustive races, or injected mid-write rollback.
Backend lint/type-check/build and Flutter analysis also pass.

### Stop Local Services

Stop Flutter with `q` and the backend with `Ctrl+C`. From the root,
`podman compose stop postgres` preserves data. **Do not use `down -v`** unless
you intend to delete the database volume. Changing an environment password does
not change an existing database's password.

## macOS Troubleshooting

<details>
<summary>Node/npm missing in a new terminal</summary>

If using fnm, add this once to `~/.zshrc` after Homebrew PATH setup:

```zsh
eval "$(fnm env --use-on-cd --shell zsh)"
```

Run `source ~/.zshrc`, `fnm use default`, and `node --version`.
If using another Node manager, use its setup instead.

</details>

<details>
<summary>Simulator missing or backend unreachable</summary>

Start an iPhone in Device Hub, then check `flutter doctor -v` and
`xcrun simctl list devices available`. Check the readiness URL on your Mac if
login cannot reach the backend. iOS simulators use `localhost`; physical phones
need your Mac's reachable LAN address. Native requests do not require CORS.

</details>

## Next Steps and Financial Rules

**Stage 1 next:** complete financial/access and end-to-end testing and polish,
including native sharing. Groups, bills, balances/settlements, and summary
preview/sharing are connected to mobile.
**Stage 2 later:** receipt-total extraction with user review and manual fallback.
No payment processing, public profile directory, collaborative editing, or
currency conversion initially.

<details>
<summary>Agreed financial rules and planned data model</summary>

- HKD integer cents; deterministic remainders by immutable participant order.
  Shares sum exactly to the total; the payer may be excluded.
- Direct debts, without offsetting or rerouting. Derive balances from bills,
  shares, and settlements rather than editable balance totals.
- Partial/full settlements reduce obligations; reject overpayments.
- Any historical settlement locks bill editing/deletion in that group.
  Removing a settlement must not unlock history.
- Archive referenced participants; exclude archived names from new bills.
- Enforce ownership and group-scoped references. Save related writes and retry
  records transactionally; reject retry-key reuse with different input.
- Bills range from 1 to 2,147,483,647 cents; zero-cent shares are allowed.

`Group`, ordered `Participant`, `Bill`, `BillShare`, `Settlement`, and
`IdempotencyRequest` records are implemented in the backend. Balances are
derived from bills and settlements rather than saved separately.

</details>
