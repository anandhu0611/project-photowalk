# Instructions for coding agents
- Read README, decision log, MVP scope, architecture, security, acceptance criteria and backlog before changing code. Treat founder-confirmed decisions as constraints; document proposed changes before implementation.
- Build vertical slices in order; do not implement paid checkout, native apps, facial duplicate matching, unrestricted DMs or scraping. No fabricated live listings, fake verification success, or claims of safety guarantees.
- Prefer TypeScript strict mode, Next.js App Router, PostgreSQL migrations, Supabase Auth/RLS, accessible responsive UI. Pin dependencies and record choices. Use server-side authorization; never trust client role or verification claims.
- Keep secrets server-only. Never commit .env or logs with personal data. Use synthetic fixtures and mock adapters only in local/test; production must fail closed if a required provider is unavailable.
- Every mutation validates inputs, enforces authorization, handles errors and records relevant audit events. Use transactional booking capacity and idempotency. Never weaken RLS to fix tests.
- For each task: inspect repo, propose scope, implement, run lint/typecheck/unit/integration tests as applicable, report exact results and limitations; update progress and decision log. Do not claim tests passed unless executed.
- No real biometric collection, external publication or production deployment until legal, vendor, budget and operational gates are approved. Never expose selfies, phone numbers, private attendance or external tokens.
- Do not invent credentials, brand assets, API permissions or vendor pricing. Ask founder only for genuine blockers; use clearly labeled placeholders elsewhere.
