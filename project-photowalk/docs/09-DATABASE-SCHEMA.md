# Logical schema (implementation contract, not executable migration)
UUID PKs unless noted; timestamptz UTC; created_at/updated_at; explicit FK deletion rules, constraints and RLS in migrations. auth.users is the authentication authority.
| Table | Principal columns / constraints |
|---|---|
| profiles | user_id PK/FK auth.users, display_name, city_id, bio, avatar_key, visibility enum private/public, age_declared_at; no phone in public view |
| user_roles | user_id, role; unique pair; admin-only grants |
| verifications | id, user_id, provider, session_ref, status, checked_at, revoked_at, retention_until; restricted; unique provider/session |
| consents | user_id, purpose, policy_version, granted_at, withdrawn_at |
| host_applications | user_id, evidence_private, status, reviewer_id, decision_reason, reviewed_at |
| hosts | user_id unique, status, probation_remaining, public_slug unique |
| states | id, name, slug unique |
| cities | id, state_id, name, slug; unique state/slug |
| categories | id, slug unique, name |
| events | id, slug unique, creator_id, source_type platform/external, category_id, city_id nullable for online, title, description, status, start_at, end_at, capacity nullable external, minimum_capacity, format, eligibility, metadata jsonb, cover_key, published_at, free boolean constrained true during MVP |
| external_sources | event_id unique, source_url, registration_url, organiser_name, verified_at, expires_at, reviewer_id, permission_note |
| event_hosts | event_id, user_id, role; unique pair |
| bookings | id, event_id, user_id, status, confirmed_at, cancelled_at; unique event/user; no external event booking |
| waitlists | booking_id unique, queued_at, offer_expires_at |
| attendance | booking_id unique, code_digest, expires_at, checked_in_at, marked_by, fallback_reason |
| reviews | booking_id unique, rating 1–5, body, status; attendance required |
| conversations | id, event_id, booking_id nullable, kind |
| conversation_members | conversation_id, user_id unique pair |
| messages | conversation_id, sender_id, body, moderation_status |
| notifications | user_id, type, channel, status, dedupe_key unique |
| reports | reporter_id nullable, event_id/target_user_id nullable, severity, status, evidence_private |
| blocks | blocker_id, blocked_id unique pair |
| suspensions | user_id, scope, start_at, end_at, reason, status |
| moderation_actions | actor_id, target_type/id, action, reason, created_at |
| audit_logs | actor_id, action, target_type/id, redacted_metadata, created_at; append-only |
| city_interests | user_id, city_id, consent_at unique pair |
| saved_events / follows | user_id + event_id or host_id unique pair (1C) |
| communities / community_members | owner, slug, status; membership unique pair (1C) |
| event_media | event_id, uploader_id, object_key, caption, rights_attested, status (1C) |
| social_connections | user_id, provider, external_id, encrypted_token_ref, scopes, expiry (1C restricted) |

## Invariants
Booking transaction locks event row, checks published status, free/platform type, eligibility, age declaration, current verification and account status; counts active confirmed bookings; inserts/reuses unique booking or waitlists. Cancellation promotes oldest eligible waitlist offer atomically; expired offers released. No oversubscription under concurrent requests. Check-in only by assigned host/admin with valid confirmed booking and code or audited fallback. Reviews only from attended booking, one per booking. External events never accept platform RSVP.
## RLS matrix
Public reads published event summaries, approved public host/profile views and approved media only. Owner reads/updates own profile, bookings, consents, saved data; sensitive statuses updated server-side. Assigned hosts read minimum roster and manage assigned events only. Conversation members read/write permitted conversation. Reports visible to reporter (limited status) and authorised moderators only. Verification/token/evidence/audit tables no public access; explicit restricted server/admin operations. Admin roles verified server-side; audit append only. Storage separate public approved assets and private quarantine/evidence buckets; signed short-lived URLs for authorised access. Test all cross-account denial paths.
## Indexes
Events (status,start_at,city_id), (category_id,start_at); bookings (event_id,status), (user_id,status); waitlist queue order; external expiry; report severity/status; notification dedupe. Add full-text search index after query profiling. Avoid storing raw biometrics unless legally approved and strictly necessary.
