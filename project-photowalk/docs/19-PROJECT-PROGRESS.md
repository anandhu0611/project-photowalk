# Progress ledger

The starter archive supplied the specification baseline.

## 5 December 2026 — Codex — B01 complete

- Extracted the starter, read `AGENTS.md`, `START_HERE.md`, `README.md` and all 19 spec documents, and ran `git init -b main` locally. Verified Git for Windows `2.56.1.windows.2` and pnpm `10.34.9` in workspace-local installs.
- Added the app shell and tokens in `app/`, typed environment validation and synthetic examples in `lib/`, and the Next.js, TypeScript, ESLint and Tailwind/PostCSS configurations. Added the Node version pin, package manifest, lockfile and `.github/workflows/checks.yml`. Updated the README, environment examples, Git ignore rules and decision log.
- Local setup uses Node.js `24.18.0`. Test and build runs set `NEXT_TELEMETRY_DISABLED=1` and `DEMO_MODE=false`. Demo mode defaults off and fails closed outside development and tests. Branding uses the working name and provisional color and typography tokens.

| Command or check | Actual result |
|---|---|
| `pnpm install --offline --frozen-lockfile --ignore-scripts --strict-peer-dependencies --store-dir "$toolRoot\pnpm-store"` | Passed against the workspace store populated from the official npm registry. |
| `pnpm lint` | Exit 0 with zero warnings. |
| `pnpm typecheck` | Exit 0 after Next.js route type generation. |
| `pnpm test` | Exit 0. All 10 environment validation cases passed. |
| `pnpm build` | Exit 0. The home route was generated as static content. |
| Chrome smoke via `next dev --hostname 127.0.0.1 --port 3210` with `DEMO_MODE=true`, then `next start --hostname 127.0.0.1 --port 3211` with `DEMO_MODE=false` | Confirmed synthetic cards, keyboard skip and preview links, layout at 320, 390 and 1,440 px, and fixture suppression in the built page. No page exceptions or external browser requests were observed. |
| `next start --hostname 127.0.0.1 --port 3212` with `DEMO_MODE=true` | Startup rejected fixture mode as expected. |

All B01 checks ran locally. The GitHub Actions workflow has no hosted run. B02 is the next backlog item and requires a separate decision about local database tooling.

## 5 December 2026 — Codex — B02 implemented and verified with embedded PostgreSQL

- Checkpointed B01 as `f515945` on `checkpoint/b01` before starting `b02/database-foundation`. Reviewed the architecture, logical schema, security policy, acceptance criteria and founder decisions. Recorded the B02 schema decisions before adding the migrations.
- Added three migrations, the Supabase CLI 3.5.0 config, rollback-only SQL test fixtures and the [B02 database runbook](B02-LOCAL-DATABASE.md). Updated the README, ignore rules and decision log. The database contains 20 application tables, with public directories separated from restricted base tables. The initial data contains 28 states, eight union territories, 46 cities and all 12 approved categories.
- Installed signed Docker Desktop 4.101.0 and the verified Supabase CLI 3.5.0. Enabled the Windows WSL and Virtual Machine Platform features. Windows reported a required restart.

| Command or check | Actual result |
|---|---|
| `node.exe work/verify-photowalk-b02.mjs outputs/project-photowalk work/photowalk-tools/pglite17` | Passed on PostgreSQL 17.5 via PGlite 0.3.14 with local stand-ins for Auth. All three migrations and 63 SQL assertions passed on each of two schema resets. All 94 reference rows kept the same IDs and seed data. No fixture users, events or reports persisted. |
| `supabase start` | Exit 1. The local Docker engine pipe was unavailable. Full Docker startup, native reset and PostgREST checks are pending. |
| `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm build` | All exited 0. The unit suite passed 10 of 10 tests. |
| `pnpm build` with `DEMO_MODE=true` | Exit 1 as expected. Production build rejected fixtures. |

The SQL suite covers account isolation, host assignment scopes, administrator MFA, role escalation denial, private data, paid-event rejection, the external-booking constraint and synthetic-event suppression. It exercises PostgreSQL policies with simulated Auth claims. Complete the native Supabase reset and API checks after the Windows restart before treating B02 as verified for B03.

## 6 December 2026 — Codex — B01 published and native B02 SQL verified

- Opened [B01 PR #1](https://github.com/anandhu0611/project-photowalk/pull/1) from `codex/b01-foundation` into `main` after GitHub granted the workflow scope. The B01 GitHub Actions checks passed.
- Verified the `docker-desktop` and `Ubuntu` distributions are running on WSL 2. Docker Desktop 4.101.0 and its 29.10.1 engine responded successfully. Enabled the local managed Supabase stack in project config and pinned the official service images in `supabase/supabase.lock`.
- Ran `supabase db reset --no-seed` and `supabase test db supabase/tests/database_foundation.test.sql` twice on the Docker-backed stack. All three migrations and all 63 SQL assertions passed both times. Each reset reproduced the same 94 reference rows with checksum `0866db89660752b8f7599c36ade16133`; zero fixture accounts, events or reports persisted.
- Stopped the Docker stack after observing wildcard Windows listeners for the API and PostgreSQL, despite the CLI displaying loopback URLs. Also started the official Supabase 3.5.0 native runtime in Ubuntu WSL using temporary state. Windows still reported a wildcard listener for the stack, so it was stopped before the HTTP tests created any accounts. The HTTP smoke checks and B03 readiness remain pending a verified loopback binding. No hosted Supabase project was connected.

## 6 December 2026 — Codex — B02 verification complete

- Rechecked [B01 PR #1](https://github.com/anandhu0611/project-photowalk/pull/1). It is open against `main` from `codex/b01-foundation` at `d07f3bd`, with 20 B01-only files and two successful GitHub Actions jobs. The original B01 checkpoint `f515945` remains intact. GitHub already held the required workflow scope.
- Preserved `40fc9f3` and all three B02 migrations. Enabled TOTP in the local config and added `supabase/tests/run-isolated.sh` and `supabase/tests/auth_boundaries.py`. The existing WSL 2 distributions and Docker engine 29.10.1 were available. Tests ran on the official Supabase 3.5.0 Linux native runtime inside a loopback-only Ubuntu network namespace. Both API and SQL bindings were verified inside that namespace.

| Command or check | Actual result |
|---|---|
| `run-isolated.sh ... reset` | Exit 0. Ran `supabase db reset --no-seed` and `supabase test db supabase/tests/database_foundation.test.sql` twice. The three migrations and 63 SQL assertions passed each time. The 94 reference rows reproduced checksum `0866db89660752b8f7599c36ade16133`. No Auth or private fixture rows persisted. |
| `run-isolated.sh ... http` | Exit 0. All 126 real-session, PostgREST and direct SQL assertions passed with six synthetic accounts. GoTrue verified both moderator and administrator TOTP challenges. AAL1 administrators and AAL2 moderators were denied role changes. The AAL2 administrator's grant and revoke were audited. Cleanup reset left all Auth fixture and private tables empty. |
| `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm build` | All exited 0. Vitest passed 10 of 10 unit tests. |
| `DEMO_MODE=true` production build | Exit 1 as expected. The production environment guard rejected fixture mode. |
| Production build with synthetic service-role canary | Exit 0. The canary and service-key patterns were absent from browser bundles and prerendered route output. |

Initial verification failures were in the test tooling: relative SQL test paths resolved outside the checkout, one CLI result parser expected a JSON object instead of a list, the direct PostgreSQL client was started with an incompatible manual library path, and the TOTP helper was missing a digest import. The final runner corrected each issue and preserved failure codes through cleanup. The SQL suite still emits a harmless temporary-schema grant warning from PostgreSQL and passes all 63 assertions. No migration or RLS policy changed.

The Windows-hosted Supabase launch remains unsuitable on this machine because of wildcard listener forwarding. The isolated runner resolves that blocker for local verification without a persistent network change. B02 meets the local acceptance gate. B03 is awaiting explicit instruction. B02 remains local and should be reconciled with `main` after any separately approved B01 merge, before opening a B02-only PR.

## 14 December 2026 — Codex — B03 public event discovery

- Built the public `/events` search and `/events/[slug]` detail pages, with URL filters, pagination, empty and unavailable states, and free/source labels. The demo contains fictional listings and no registration links. Live external links and verification timestamps come from the existing RLS-protected directory view. Booking and editorial workflows are outside B03.
- B03 is on `b03/public-event-discovery` based on verified B02 checkpoint `d3e3c7b`. B02 PR #2 is a separate review. No deployment was performed.
- Lint, type checking, 15 unit tests, the production build, and production rejection of fixture mode passed. The initial sandboxed production build blocked the PostCSS worker's loopback connection; it passed with loopback access.
- Two embedded PostgreSQL 17 replays applied all four migrations. Each replay passed 63 existing SQL assertions and six new source-visibility assertions, reproduced 94 reference rows, and left no fixture records. Native Supabase replay was unavailable because the temporary WSL cache had been cleared and the Docker engine was stopped. The live PostgREST path was checked with a mocked transport.
- Verified the demo preview over HTTP for filtered results, an empty city, a fictional external listing without registration, and a missing-event 404. Headless Chrome verified form submission and detail navigation, and confirmed no horizontal overflow at 320, 390, and 1,440 pixels.

## 14 December 2026 — Codex — B03 native verification complete

- Merged B02 PR #2 and opened B03 PR #3 against the resulting `main`. Restored the pinned official Supabase artifacts and Node binary from their published SHA-256 checksums. Kept artifact staging and verification in one Ubuntu WSL session because the temporary cache was cleared between sessions.
- Applied all four migrations on native Supabase inside a loopback-only Ubuntu network namespace, then passed all 69 SQL assertions. The compiled B03 adapter used the local publishable key against real PostgREST. City, category, title, format, reviewed external links and verification timestamp worked. Unreviewed, expired, draft, ended and marked synthetic listings stayed unavailable.
- Exercised temporary published-listing shapes only inside the isolated test database. Deleted test rows and verified the cleanup reset left 94 reference rows and zero fixtures. No hosted project was connected.

## Update template
Date / agent / task ID / status / files changed / commands and actual results / decisions / blockers / next task. Never mark incomplete work as done.
