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

## B02 implementation decisions — 5 December 2026

- Apply the logical schema to directory reference data, profiles, access roles, verification and consent records, host applications and assignments, events and external sources, booking/attendance prerequisites, reports, suspensions and audit records. Conversation, notification, block, city-interest, media and retention features remain in their later slices. B02 provides no application workflows.
- Keep sensitive base tables in the unexposed `photowalk_private` schema. Public directories project only approved fields. A dedicated non-login role owns these projections and is itself subject to row-level security. Use a separate approval timestamp for explicitly public profiles and a status field for a reporter's limited view.
- Add a server-managed `is_synthetic` marker on events and exclude marked rows from API event reads in every environment. Only geography and category references persist after local reset. Test identities, events and private evidence live in local, rollback-only test transactions.
- Add source-type discriminator columns to bookings and external sources for composite foreign keys. Reviews reference a recorded check-in timestamp in addition to the booking ID. Keep booked events, booking identities and event ownership references restricted on deletion until the retention workflow defines explicit removal or anonymisation. Preserve audit records and detach deleted staff or reporter identities where their reference is optional.
- Model application roles as database-managed assignments. Require an administrator role and MFA (AAL2) for role changes and moderator-level private reads. The local migration operator can bootstrap the first administrator outside the API. Client metadata confers no access. Profiles are private by default.
- Use text checks for bounded application statuses and one shared enum for event sources. Store an attendance code digest as bytes and apply a SHA-256 length constraint. No plaintext codes or biometric artefacts are stored by the B02 test fixtures.
- Use the Supabase CLI 3.5 managed Docker stack and its generated service lock. Windows reserved the default ports. Both the legacy and managed Docker paths opened Windows listeners on all interfaces despite the reported loopback URLs. The runtime was stopped after verification. Check actual host bindings before enabling API access.

## B02 Auth verification decision — 6 December 2026

- Enable TOTP enrollment and verification in the local Supabase config so the suite can obtain genuine AAL2 sessions. Public signup stays disabled. Perform Auth and PostgREST tests in an isolated Ubuntu network namespace with only a loopback interface, to prevent the Windows listener forwarding seen in the earlier attempts. Use temporary synthetic identities and clear their data with a local reset.
- Keep the B02 schema and RLS migrations intact. The isolated suite uses actual Auth-issued tokens for HTTP tests. Direct SQL checks set the database role and the claims from sessions validated by GoTrue to exercise grants and policies on relations that PostgREST does not expose.

## B03 implementation decisions — 14 December 2026

- Keep B03 on a separate branch based on verified B02 while PR #2 is open. Build read-only public discovery around the RLS-protected directory and add only reviewed external-source fields to its public projection.
- Use URL filters for title, city, category, India-local date and format. Archive handling returns unavailable for expired, unpublished or unreviewed events until an archive policy is approved. Booking, editorial submission and city notification workflows remain in later slices.
- Use the existing local demo switch for fictional cards. Live directory reads use a publishable key only. Demo cards contain no outbound registration URLs.

## Open gates
Brand/domain; legal operating/entity obligations; privacy/biometric retention and consent; exact provider costs/regions/DLT; Meta scopes and approval; women-only eligibility policy; support staffing and insurance; initial host supply; external listing permission; actual budget inclusions. Commission and payment settlement deferred.
## Sources
Original Project Photowalk - Blueprint v1 (5 Dec 2026), sections 1–14; founder decision submission and V2.1 conversation. Competitor URL list: https://www.photowalk.me/ , https://photowalksindia.com/ , https://pwip.in/ . Prior competitor observations are hypotheses for product planning, not a fresh audit. Verify vendor documentation and law before implementation.
