# Decision log
## Founder confirmed — 5 December 2026
Community-first and commercial later; Pan India; all photography-related events; below INR 5,000/month; participants 18+; OTP + mandatory selfie at booking; anyone can organise after manual approval; women-only from launch; free-only launch; future commission undecided; brand-neutral; entity registration undecided; camera and smartphone users; English; user-selected profile visibility; verified external listings; fetch Instagram profile where available.
## Proposed implementation defaults (not independently founder-confirmed)
D01 Live selfie with liveness before first booking, reusable unless risk/revocation; no 1:N or raw storage by default. D02 Free-only applies to external listings too. D03 National availability with concentrated recruitment. D04 Directory 1A, participation 1B, retention 1C. D05 Manual Instagram linking first; authorised professional-account import conditional. D06 Next.js/Supabase stack and provisional vendors. D07 Host probation 3 events/12 participants, public/daylight; category risk gating. D08 Private profile default until explicit choice. D09 External competitions initially outbound rather than building submission judging. D10 Budget estimate excludes labour/legal/tax/marketing; clarify ceiling. These defaults may be revised by founder; record changes here.
## B01 implementation decisions — 5 December 2026

- Pin Node.js 24 LTS and pnpm 10. Use Next.js App Router, strict TypeScript, Tailwind CSS and Vitest. Introduce shadcn/ui components when the backlog needs interactive primitives.
- Use ESLint 10 with the official Next.js Core Web Vitals, TypeScript and React Hooks rule sets.
- Keep the shell on loopback. The existing `DEMO_MODE` switch opts into synthetic examples in development or tests. Defaults and production builds have fixtures disabled. B01 has no vendor settings to validate or require.
- Keep the typography and palette provisional. Example formats have no dates, venues, organisers or booking links.

## Open gates
Brand/domain; legal operating/entity obligations; privacy/biometric retention and consent; exact provider costs/regions/DLT; Meta scopes and approval; women-only eligibility policy; support staffing and insurance; initial host supply; external listing permission; actual budget inclusions. Commission and payment settlement deferred.
## Sources
Original Project Photowalk - Blueprint v1 (5 Dec 2026), sections 1–14; founder decision submission and V2.1 conversation. Competitor URL list: https://www.photowalk.me/ , https://photowalksindia.com/ , https://pwip.in/ . Prior competitor observations are hypotheses for product planning, not a fresh audit. Verify vendor documentation and law before implementation.
