# Project Photowalk — Codex starter repository
Version 2.1 specifications | B03 public event directory

India-first, community-first photography event discovery and participation platform. English, adults only, free launch, camera and smartphone users, brand-neutral, monthly operating ceiling below INR 5,000.

## Start in Codex
Read AGENTS.md, docs/18-DECISION-LOG.md and docs/19-PROJECT-PROGRESS.md before changing the application. START_HERE.md records the initial scaffold instructions and the workflow for later slices. Implement one backlog slice at a time. No real user data until launch gates are satisfied.

## Source of truth
Founder decisions recorded in docs/18-DECISION-LOG.md override Blueprint v1 and earlier proposals. MVP release boundaries in docs/03-MVP-SCOPE.md override aspirational features.

## Run the local preview

Use Node.js 24.18.0 and pnpm 10.34.9. Run the commands below from the `project-photowalk` directory. On a fresh checkout run `pnpm.cmd install --frozen-lockfile --ignore-scripts` first. Start the development server:

```powershell
$env:NEXT_TELEMETRY_DISABLED = '1'
$env:DEMO_MODE = 'true'
pnpm.cmd dev
```

Open the [local event directory](http://127.0.0.1:3000/events). Sample events are fictional and have no registration links. Fixture mode is available in development and tests only. The development and built servers bind to loopback.

For database-backed reads, set `DEMO_MODE=false` and provide the Supabase URL and publishable key from a local environment with the B03 migration applied. See `.env.example`. The public directory uses read-only projections and does not require a service-role key.

## Verify B01

```powershell
$env:NEXT_TELEMETRY_DISABLED = '1'
$env:DEMO_MODE = 'false'
pnpm.cmd lint
pnpm.cmd typecheck
pnpm.cmd test
pnpm.cmd build
```

CI runs those checks with a frozen lockfile. The local preview needs no provider credentials.

## Local database

Use the [B02 database runbook](docs/B02-LOCAL-DATABASE.md) for Supabase setup, migrations, reset and database permission tests.
