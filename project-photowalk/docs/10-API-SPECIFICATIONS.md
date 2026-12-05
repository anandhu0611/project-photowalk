# API contract (proposed JSON HTTP routes)
All mutation requests validate schema, session, CSRF/origin where applicable, rate limits and permissions. Errors: {code,message,requestId}; no internal details. Pagination cursor/limit capped 50. 401 unauthenticated, 403 forbidden, 404 unavailable, 409 conflict, 422 invalid, 429 rate limit, 503 provider unavailable.
| Method + path | Auth | Contract |
|---|---|---|
| GET /api/events | public | city/category/date/format/equipment/skill/cursor → published summaries |
| GET /api/events/:slug | public | detail; no private roster |
| POST /api/external-submissions | authenticated or admin | sourceUrl, event fields → pending review; no auto publish |
| POST /api/auth/otp/start | public | phone → challenge; generic response, bot/rate control |
| POST /api/auth/otp/verify | public | challenge/code → session via approved auth flow |
| POST /api/verification/start | attendee | consent version → opaque provider session |
| POST /api/verification/complete | attendee | session reference → server fetches provider result, bound to user; never trusts client success |
| PATCH /api/profile | owner | allowed fields and visibility |
| POST /api/host/applications | attendee | evidence → pending |
| POST /api/host/events | approved host | validated category fields → draft |
| PATCH /api/host/events/:id | assigned host | revision + editable fields; material changes trigger review |
| POST /api/events/:id/bookings | verified attendee | eligibility declaration; Idempotency-Key → confirmed/waitlisted |
| POST /api/bookings/:id/cancel | owner | reason optional → cancelled |
| POST /api/bookings/:id/check-in | assigned host | code or audited fallback → attendance |
| POST /api/bookings/:id/review | attended owner | rating/body → review |
| POST /api/events/:id/announcements | assigned host | text → queued notification |
| POST /api/conversations/:id/messages | member | text → message subject to moderation |
| POST /api/reports | authenticated / public safety form | target, reason, details → receipt |
| POST /api/admin/decisions | scoped moderator | target, action, reason, revision → audited decision |
| POST /api/account/deletion | owner | reauth → deletion request |
| GET /api/instagram/connect | owner | OAuth state/PKCE where supported → authorised consent flow (1C) |
| GET /api/instagram/callback | owner-bound state | code/state → secure token exchange (1C) |
| DELETE /api/instagram/connection | owner | disconnect, revoke where supported, remove imported data per policy |

Use provider-native auth endpoints instead of custom OTP endpoints where appropriate. No live provider integration until contracts are verified. API paths are proposed, not implemented.
