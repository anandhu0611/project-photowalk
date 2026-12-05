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

## Update template
Date / agent / task ID / status / files changed / commands and actual results / decisions / blockers / next task. Never mark incomplete work as done.
