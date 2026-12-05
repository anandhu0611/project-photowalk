# Ordered Codex backlog
| ID | Slice | Dependencies | Exit criteria |
|---|---|---|---|
| B01 | Scaffold, CI, env validation, design tokens | none | lint/typecheck/test/build run; no live vendors |
| B02 | Postgres migrations, RLS, seeded synthetic geography/categories | B01 | cross-account denial tests; reproducible reset |
| B03 | Public event search/detail and empty states | B02 | A01–04; mobile layout |
| B04 | Admin auth and external editorial queue | B02–03 | role tests A03,A17; expiry and source review |
| B05 | SEO, city interest, analytics and directory deployment checks | B03–04 | metadata, sitemap, consent gate; 1A review |
| B06 | OTP, age, profile/privacy and recovery | B02 | A05–06,A14; vendor gate for live |
| B07 | Liveness adapter and consent lifecycle | B06 | A07,A18; sandbox and privacy gate |
| B08 | Host applications, approval and event authoring | B06 | A11; probation rules |
| B09 | RSVP, waitlist, cancellation transactions | B07–08 | A08–10,A15; concurrency tests |
| B10 | Check-in and participant reviews | B09 | A12–13 |
| B11 | Announcements, messaging, reminders and moderation | B08–10 | A16,A24; notification retry and audit |
| B12 | Hardening and 1B release review | B05–11 | A21–23; restore drill; operational/legal/budget gates |
| B13 | Saves, follows, communities, recaps and recurring templates | B12 | privacy, rights and storage tests |
| B14 | Instagram official integration | B13 + Meta approval | A19–20; manual fallback remains |
| B15 | 1C release review | B13–14 or defer import | retention and cost review |

Phase 2 commercial and native app are not authorised for implementation. Each slice must update progress and decision log. Do not proceed past unresolved live launch gates; local synthetic development can continue.
