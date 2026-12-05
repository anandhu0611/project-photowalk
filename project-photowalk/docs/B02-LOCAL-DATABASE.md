# B02 local database

## Local startup and verification

Use Supabase CLI 3.5.0 and the local Docker Desktop engine. The CLI selects the local database by default. Run from the project folder. The Supabase config exposes only the `public` schema, disables automatic grants and signup, and leaves unused services off. The application has no database client in B02.

Create a Docker bridge with a loopback host binding once, before starting the stack. Inspect the existing network option before reusing a network of the same name.

```powershell
docker network create --driver bridge --opt com.docker.network.bridge.host_binding_ipv4=127.0.0.1 photowalk-local
docker network inspect photowalk-local --format '{{json .Options}}'

$env:DO_NOT_TRACK = '1'
$env:SUPABASE_TELEMETRY_DISABLED = '1'
supabase --network-id photowalk-local start | Out-Null
```

Use the workspace CLI at `../../work/photowalk-tools/supabase/supabase.exe` if `supabase` is absent from PATH. Check that the engine published the service ports on loopback using `docker ps` before using the stack. [Docker bridge networking](https://docs.docker.com/engine/network/drivers/bridge/)

Resetting discards data in the local stack. The repeat run checks that migrations and the reference data can be recreated.

```powershell
supabase --network-id photowalk-local db reset --no-seed
supabase --network-id photowalk-local test db supabase/tests/database_foundation.test.sql
supabase --network-id photowalk-local db reset --no-seed
supabase --network-id photowalk-local test db supabase/tests/database_foundation.test.sql
```

The versioned reference-data migration seeds 28 states, eight union territories, 46 cities and all 12 categories. Synthetic users, events and evidence are inserted inside the test transaction and rolled back. The public and authenticated event policies both exclude synthetic events. [Supabase database testing](https://supabase.com/docs/guides/database/testing)

## Tables and relationships

| Area | Tables and links |
|---|---|
| Reference data | `states`, `cities`, `categories`. Each city belongs to a state or union territory. |
| Accounts and verification | `profiles`, `user_roles`, `verifications`, `consents`. All belong to `auth.users`. Profiles optionally link to a city. A provider/session pair identifies a verification. |
| Hosting and directory | `host_applications`, `hosts`, `events`, `external_sources`, `event_hosts`. Events link to a creator, category and applicable city. Host assignments join events to approved hosts. External source records use a foreign key restricted to external events. |
| Participation prerequisites | `bookings`, `waitlists`, `attendance`, `reviews`. A booking joins one account and platform event, once per pair. Waitlist and attendance each have at most one row per booking. A review requires the booking's recorded check-in. All events are free. |
| Moderation and audit | `reports`, `suspensions`, `moderation_actions`, `audit_logs`. Reports can refer to an event, reporter and target account. Suspensions belong to accounts. Moderation and audit records retain their target ID after optional actor or reporter references are detached. |

Account data that belongs solely to the user cascades where the schema permits. Events with bookings and accounts with booking or event records use restrictive deletion. Retention and anonymisation remain open before production.

## Access boundaries

- Anonymous readers can query reference data and approved public projections. Directory views are owned by an isolated role that cannot log in or bypass RLS. Event reads require a current published event, plus a current reviewed source for external events. Source URLs are held for the later directory slice.
- Authenticated users can read their own profile, booking, consent and limited report status. An approved host with the host role can read their own assignments. Hosts have no attendee-roster or attendance-write permission in B02.
- Moderators at AAL2 can read review metadata. Administrators at AAL2 can additionally read verification status and audit entries and grant or revoke roles for other accounts through the audited role RPC. The first administrator assignment is a database-operator operation. Caller-editable metadata cannot confer an application role.
- Auth email/phone, attendance digests, raw evidence, verification provider references and audit data lack public access. Status views exclude evidence and provider references. Booking, verification, attendance, review and moderation workflows have deferred write surfaces.

The B02 verification uses PostgreSQL roles and simulated Auth claims. The full local Supabase run additionally exercises the actual Auth schema, PostgREST projection paths and the Docker reset command. Keep the database local and do not use real identities or vendor credentials.
