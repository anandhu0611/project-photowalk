# B02 local database

## Local startup and verification

Use the official Supabase CLI 3.5.0 Linux binary in Ubuntu WSL. The managed stack is enabled in the project config and pins its official service artifacts through `supabase/supabase.lock`. The config exposes only the `public` schema, disables automatic grants and public signup, and enables local TOTP for synthetic MFA testing. The application has no database client in B02.

**Network isolation.** Earlier Docker and non-isolated Ubuntu runs printed loopback URLs while Windows showed listeners on all interfaces. Use the isolated runner below. It brings up loopback inside a temporary Linux network namespace with no host-facing interface, runs Supabase and the tests as a regular Ubuntu user, and stops the stack on exit. It makes no persistent Windows or WSL network changes.

In an Ubuntu WSL shell, set `project` to the absolute Git checkout path, `cli` to the official Linux CLI binary, and `state` to a user-owned `/tmp/photowalk-b02.*` directory with a warmed cache of the pinned native service artifacts. The current Windows workspace has the Linux binary in `work/photowalk-tools/supabase-linux` and records the temporary cache path in `work/photowalk-wsl-state.txt`. The namespace has no internet access. If staging a fresh state directory, copy only the pinned service cache from a trusted local Supabase cache.

```bash
sudo unshare --net /bin/bash "$project/supabase/tests/run-isolated.sh" "$(id -un)" "$cli" "$project" "$state" reset
sudo unshare --net /bin/bash "$project/supabase/tests/run-isolated.sh" "$(id -un)" "$cli" "$project" "$state" http
```

The `reset` mode runs `supabase db reset --no-seed` and `supabase test db ...` against the isolated stack twice. The versioned reference-data migration seeds 28 states, eight union territories, 46 cities and all 12 categories. The runner checks that all 94 records have the same checksum after both resets and that SQL fixtures roll back. [Supabase database testing](https://supabase.com/docs/guides/database/testing)

The `http` mode resets before and after running `auth_boundaries.py`. It uses six synthetic accounts, real GoTrue sessions, actual moderator and administrator TOTP challenges, PostgREST requests, and direct SQL tests with claims from those verified sessions. The test keys are read in memory from the isolated local CLI status. Never send real identities or credentials to this suite. The public and authenticated event policies both exclude synthetic events. [Supabase managed stack commands](https://github.com/supabase/cli/blob/v3.5.0/apps/cli/docs/stack-commands.md)

For B03, compile the directory adapter with `node supabase/tests/compile-directory.mjs <scratch-directory>` from the project checkout using its installed TypeScript dependency. Stage the pinned Linux Node binary at `$state/node/bin/node`, then invoke the same isolated runner with `directory <absolute-compiled-directory>` in place of `reset`. It runs both SQL suites and exercises the actual adapter with a local publishable key, then resets and checks that only the reference data remains. Keep staging and execution in the same WSL session when the distribution clears its temporary storage at shutdown.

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

The 63-assertion SQL suite covers DDL constraints and RLS with simulated claims. The separate 126-assertion Auth suite exercises signed-in AAL1 and AAL2 sessions, PostgREST exposure rules, and underlying table permissions. The role-promotion test is temporary and audited. Hard deletion and retention policy for production data remain outside B02.

For frontend regression checks, run `pnpm lint`, `pnpm typecheck`, `pnpm test`, and `pnpm build` from the project root with `DEMO_MODE=false`. A separate `pnpm build` with `DEMO_MODE=true` must exit nonzero. Build once with a synthetic server-side `SUPABASE_SERVICE_ROLE_KEY` canary and check that neither `.next/static` nor `.next/server/app` contains its value or a public service-key signature. Use a synthetic canary instead of a real service credential.
