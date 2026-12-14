-- Local tests only. Identity and event fixtures are transactional and never shipped by reset.
begin;

create temporary table test_session_marker (unused boolean) on commit drop;

create function pg_temp.check_result(description text, condition boolean)
returns text language sql
as $$
  select case when condition is true then 'ok - ' else 'not ok - ' end || description;
$$;

create function pg_temp.check_error(description text, expected_state text, statement text)
returns text language plpgsql
as $$
begin
  execute statement;
  return 'not ok - ' || description || ' (statement unexpectedly succeeded)';
exception when others then
  return case when sqlstate = expected_state then 'ok - ' || description
    else 'not ok - ' || description || ' (expected ' || expected_state || ', got ' || sqlstate || ')' end;
end;
$$;

do $$
begin
  execute format('grant usage on schema %I to anon, authenticated',
    (select nspname from pg_namespace where oid = pg_my_temp_schema()));
end;
$$;
grant execute on function pg_temp.check_result(text, boolean), pg_temp.check_error(text, text, text)
  to anon, authenticated;

select '1..63';

insert into auth.users (id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select id::uuid, 'authenticated', 'authenticated', alias || '@fixture.example.invalid',
  '{"photowalk_test_fixture":true}'::jsonb, '{}'::jsonb, now(), now()
from (values
  ('b0200000-0000-4000-8000-000000000001', 'synthetic-photographer-a'),
  ('b0200000-0000-4000-8000-000000000002', 'synthetic-photographer-b'),
  ('b0200000-0000-4000-8000-000000000003', 'synthetic-host-a'),
  ('b0200000-0000-4000-8000-000000000004', 'synthetic-host-b'),
  ('b0200000-0000-4000-8000-000000000005', 'synthetic-moderator'),
  ('b0200000-0000-4000-8000-000000000006', 'synthetic-administrator'),
  ('b0200000-0000-4000-8000-000000000007', 'synthetic-pending-host')
) as fixture(id, alias);

insert into photowalk_private.profiles (user_id, display_name, visibility, directory_approved_at, age_declared_at) values
  ('b0200000-0000-4000-8000-000000000001', '[SYNTHETIC] Photographer A', 'private', now(), now()),
  ('b0200000-0000-4000-8000-000000000002', '[SYNTHETIC] Photographer B', 'public', null, now()),
  ('b0200000-0000-4000-8000-000000000003', '[SYNTHETIC] Host A', 'public', now(), null),
  ('b0200000-0000-4000-8000-000000000004', '[SYNTHETIC] Host B', 'private', null, null);

insert into photowalk_private.user_roles (user_id, role) values
  ('b0200000-0000-4000-8000-000000000001', 'photographer'),
  ('b0200000-0000-4000-8000-000000000002', 'photographer'),
  ('b0200000-0000-4000-8000-000000000003', 'host'),
  ('b0200000-0000-4000-8000-000000000004', 'host'),
  ('b0200000-0000-4000-8000-000000000005', 'moderator'),
  ('b0200000-0000-4000-8000-000000000006', 'administrator'),
  ('b0200000-0000-4000-8000-000000000007', 'host');

insert into photowalk_private.hosts (user_id, status, public_slug) values
  ('b0200000-0000-4000-8000-000000000003', 'approved', 'synthetic-host-a'),
  ('b0200000-0000-4000-8000-000000000004', 'approved', 'synthetic-host-b'),
  ('b0200000-0000-4000-8000-000000000007', 'pending', 'synthetic-pending-host');

insert into photowalk_private.host_applications (user_id, evidence_private)
values ('b0200000-0000-4000-8000-000000000007', '{"note":"SYNTHETIC test evidence"}');

insert into photowalk_private.events
  (id, slug, creator_id, source_type, category_id, title, description, status,
   start_at, end_at, capacity, format, published_at, is_synthetic)
select id::uuid, slug, 'b0200000-0000-4000-8000-000000000003', source_type::photowalk_private.event_source,
  (select id from public.categories where slug = 'photowalks'), title, '[SYNTHETIC] Local validation fixture',
  'published', now() + interval '7 days', now() + interval '7 days 2 hours', capacity, 'online', now(), true
from (values
  ('b0210000-0000-4000-8000-000000000001', 'synthetic-platform-test', 'platform', '[SYNTHETIC] Platform event', 8),
  ('b0210000-0000-4000-8000-000000000002', 'synthetic-external-test', 'external', '[SYNTHETIC] External event', null)
) as fixture(id, slug, source_type, title, capacity);

insert into photowalk_private.external_sources
  (event_id, source_url, registration_url, organiser_name, verified_at, expires_at)
values
  ('b0210000-0000-4000-8000-000000000002', 'https://fixture.example.invalid/source',
   'https://fixture.example.invalid/registration', '[SYNTHETIC] Organiser', now() - interval '1 day', now() + interval '9 days');

insert into photowalk_private.event_hosts (event_id, user_id, role) values
  ('b0210000-0000-4000-8000-000000000001', 'b0200000-0000-4000-8000-000000000003', 'lead'),
  ('b0210000-0000-4000-8000-000000000001', 'b0200000-0000-4000-8000-000000000007', 'co_host');

insert into photowalk_private.bookings (id, event_id, user_id, status, confirmed_at) values
  ('b0220000-0000-4000-8000-000000000001', 'b0210000-0000-4000-8000-000000000001',
   'b0200000-0000-4000-8000-000000000001', 'confirmed', now()),
  ('b0220000-0000-4000-8000-000000000002', 'b0210000-0000-4000-8000-000000000001',
   'b0200000-0000-4000-8000-000000000002', 'confirmed', now());

insert into photowalk_private.verifications (user_id, provider, session_ref, status)
values ('b0200000-0000-4000-8000-000000000001', 'synthetic-test', 'synthetic-ref-1', 'pending');

insert into photowalk_private.consents (user_id, purpose, policy_version) values
  ('b0200000-0000-4000-8000-000000000001', 'synthetic-test', 'fixture-1'),
  ('b0200000-0000-4000-8000-000000000002', 'synthetic-test', 'fixture-1');

insert into photowalk_private.reports (id, reporter_id, severity, reason, evidence_private)
values ('b0230000-0000-4000-8000-000000000001', 'b0200000-0000-4000-8000-000000000001',
  'medium', '[SYNTHETIC] Report', '{"note":"SYNTHETIC private moderation evidence"}');

select pg_temp.check_result('RLS enabled on every private application table', (select count(*) = 17 and bool_and(relrowsecurity)
  from pg_class join pg_namespace on pg_namespace.oid = pg_class.relnamespace
  where nspname = 'photowalk_private' and relkind = 'r'));

select pg_temp.check_result('directory view owner cannot log in or bypass RLS', (select not rolcanlogin and not rolbypassrls and not rolsuper
  from pg_roles where rolname = 'photowalk_public_reader'));

select pg_temp.check_result('directory view owner has no create privilege', not has_schema_privilege('photowalk_public_reader', 'public', 'CREATE'));

select pg_temp.check_error('platform event must be free', '23514', $$update photowalk_private.events set free = false where slug = 'synthetic-platform-test'$$);

select pg_temp.check_error('external event must be free', '23514', $$update photowalk_private.events set free = false where slug = 'synthetic-external-test'$$);

select pg_temp.check_error('external event cannot accept a platform booking', '23503', $$insert into photowalk_private.bookings (event_id, user_id, status)
    values ('b0210000-0000-4000-8000-000000000002', 'b0200000-0000-4000-8000-000000000001', 'waitlisted')$$);

select pg_temp.check_error('booking cannot opt out of the platform discriminator', '23514', $$insert into photowalk_private.bookings (event_id, event_source_type, user_id, status)
    values ('b0210000-0000-4000-8000-000000000002', 'external', 'b0200000-0000-4000-8000-000000000001', 'waitlisted')$$);

select pg_temp.check_error('booking uniqueness prevents duplicate event and user pairs', '23505', $$insert into photowalk_private.bookings (event_id, user_id, status)
    values ('b0210000-0000-4000-8000-000000000001', 'b0200000-0000-4000-8000-000000000001', 'waitlisted')$$);

select pg_temp.check_error('event with a platform booking cannot change source type', '23503', $$update photowalk_private.events set source_type = 'external' where slug = 'synthetic-platform-test'$$);

select pg_temp.check_error('deletion cannot remove an event that has bookings', '23503', $$delete from photowalk_private.events where slug = 'synthetic-platform-test'$$);

select pg_temp.check_error('platform events cannot carry an external-source record', '23503', $$insert into photowalk_private.external_sources (event_id, source_url, registration_url, organiser_name) values
    ('b0210000-0000-4000-8000-000000000001', 'https://fixture.example.invalid/source',
     'https://fixture.example.invalid/register', '[SYNTHETIC] Invalid source')$$);

select pg_temp.check_error('source URLs require HTTPS', '23514', $$update photowalk_private.external_sources set source_url = 'http://fixture.example.invalid/test'$$);

select pg_temp.check_error('verification provider session is unique', '23505', $$insert into photowalk_private.verifications (user_id, provider, session_ref, status) values
    ('b0200000-0000-4000-8000-000000000002', 'synthetic-test', 'synthetic-ref-1', 'pending')$$);

select pg_temp.check_error('attendance rejects an incorrectly sized digest', '23514', $$insert into photowalk_private.attendance (booking_id, code_digest, expires_at) values
    ('b0220000-0000-4000-8000-000000000001', decode('aa', 'hex'), now() + interval '1 hour')$$);

insert into photowalk_private.attendance (booking_id, code_digest, expires_at)
values ('b0220000-0000-4000-8000-000000000001', decode(repeat('ab', 32), 'hex'), now() + interval '1 hour');

select pg_temp.check_error('review requires a recorded check-in', '23503', $$insert into photowalk_private.reviews (booking_id, attendance_checked_in_at, rating, body)
    values ('b0220000-0000-4000-8000-000000000001', now(), 5, '[SYNTHETIC] Review')$$);

update photowalk_private.attendance set checked_in_at = now()
where booking_id = 'b0220000-0000-4000-8000-000000000001';
insert into photowalk_private.reviews (booking_id, attendance_checked_in_at, rating, body)
select booking_id, checked_in_at, 5, '[SYNTHETIC] Review' from photowalk_private.attendance;

select pg_temp.check_result('a review can reference a completed attendance record', (select count(*) = 1 from photowalk_private.reviews));

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';

select pg_temp.check_result('anonymous reference reads return all states and union territories', (select count(*) filter (where kind = 'state') = 28 and count(*) filter (where kind = 'union_territory') = 8 from public.states));

select pg_temp.check_result('anonymous reference reads include one city in every region', (select count(*) = 46 and count(distinct state_id) = 36 from public.cities));

select pg_temp.check_result('anonymous reference reads include exactly the 12 categories', (select array_agg(slug order by slug) = array[
    'camera-and-lens-events','competitions','exhibitions','festivals','masterclasses','meetups',
    'online-events','photobook-launches','photowalks','talks','tours','workshops'] from public.categories));

select pg_temp.check_result('anonymous profiles contain only explicitly public approved rows', (select array_agg(display_name) = array['[SYNTHETIC] Host A'] from public.profile_directory));

select pg_temp.check_result('anonymous host directory hides a private host profile', (select array_agg(public_slug) = array['synthetic-host-a'] from public.host_directory));

select pg_temp.check_result('published synthetic events are absent from the public directory', (select count(*) = 0 from public.event_directory));

select pg_temp.check_error('anonymous caller cannot read the users table', '42501', $$select email from auth.users$$);

select pg_temp.check_error('anonymous caller cannot read own-profile endpoint', '42501', $$select * from public.my_profile$$);

select pg_temp.check_error('anonymous caller cannot read verification records', '42501', $$select * from photowalk_private.verifications$$);

select pg_temp.check_error('anonymous caller cannot read moderation evidence', '42501', $$select evidence_private from photowalk_private.reports$$);

select pg_temp.check_error('anonymous caller cannot run the role function', '42501', $$select public.set_photowalk_role('b0200000-0000-4000-8000-000000000001','administrator',true)$$);

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2","user_metadata":{"role":"administrator"},"app_metadata":{"role":"administrator"}}';

select pg_temp.check_result('photographer can read their own private profile only', (select array_agg(display_name) = array['[SYNTHETIC] Photographer A'] from public.my_profile));

select pg_temp.check_result('photographer cannot read another account profile', (select count(*) = 0 from public.my_profile where user_id = 'b0200000-0000-4000-8000-000000000002'));

select pg_temp.check_result('photographer can read their booking but not another account booking', (select array_agg(id) = array['b0220000-0000-4000-8000-000000000001'::uuid] from public.my_bookings));

select pg_temp.check_result('consent queries are account-scoped', (select count(*) = 1 from public.my_consents));

select pg_temp.check_result('reporter sees only their limited report status', (select count(*) = 1 from public.my_reports where status = 'open'));

select pg_temp.check_result('photographer cannot read verification rows', (select count(id) = 0 from photowalk_private.verifications));

select pg_temp.check_error('reporter cannot read their raw moderation evidence', '42501', $$select evidence_private from photowalk_private.reports$$);

select pg_temp.check_error('photographer cannot self-grant by writing the role table', '42501', $$insert into photowalk_private.user_roles (user_id, role) values ('b0200000-0000-4000-8000-000000000001','administrator')$$);

select pg_temp.check_error('forged metadata with MFA does not grant administrator access', '42501', $$select public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','administrator',true)$$);

select pg_temp.check_error('clients cannot mark their own profiles directory-approved', '42501', $$update photowalk_private.profiles set directory_approved_at = now()$$);

select pg_temp.check_error('browser role cannot start a booking workflow', '42501', $$insert into photowalk_private.bookings (event_id,user_id,status)
    values ('b0210000-0000-4000-8000-000000000001','b0200000-0000-4000-8000-000000000001','waitlisted')$$);

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal1"}';

select pg_temp.check_result('cross-account reporter status is denied', (select count(*) = 0 from public.my_reports));

select pg_temp.check_result('second account sees their own booking only', (select array_agg(id) = array['b0220000-0000-4000-8000-000000000002'::uuid] from public.my_bookings));

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal1"}';

select pg_temp.check_result('approved assigned host sees their assignment', (select count(*) = 1 from public.my_event_assignments where role = 'lead'));

select pg_temp.check_result('approved host cannot see another host assignment', (select count(*) = 0 from photowalk_private.event_hosts where user_id = 'b0200000-0000-4000-8000-000000000007'));

select pg_temp.check_result('assigned host cannot see a synthetic event through base-table access', (select count(id) = 0 from photowalk_private.events));

select pg_temp.check_result('assigned host cannot access other accounts booking history', (select count(*) = 0 from public.my_bookings));

select pg_temp.check_error('assigned host cannot read attendance-code digests', '42501', $$select code_digest from photowalk_private.attendance$$);

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000004","role":"authenticated","aal":"aal1"}';

select pg_temp.check_result('approved unassigned host sees no assignments', (select count(*) = 0 from public.my_event_assignments));

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000007","role":"authenticated","aal":"aal1"}';

select pg_temp.check_result('pending host cannot use a pre-existing assignment', (select count(*) = 0 from public.my_event_assignments));

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000005","role":"authenticated","aal":"aal1"}';

select pg_temp.check_result('moderator without AAL2 cannot read another account report metadata', (select count(id) = 0 from photowalk_private.reports));

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000005","role":"authenticated","aal":"aal2"}';

select pg_temp.check_result('MFA moderator can read review queue metadata', (select count(id) = 1 from photowalk_private.reports));

select pg_temp.check_error('MFA moderator cannot grant roles', '42501', $$select public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','host',true)$$);

select pg_temp.check_error('MFA moderator cannot directly read raw report evidence', '42501', $$select evidence_private from photowalk_private.reports$$);

select pg_temp.check_error('MFA moderator cannot directly read host application evidence', '42501', $$select evidence_private from photowalk_private.host_applications$$);

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000006","role":"authenticated","aal":"aal1"}';

select pg_temp.check_error('administrator requires MFA to grant roles', '42501', $$select public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','host',true)$$);

select pg_temp.check_result('administrator without MFA cannot read verification status', (select count(id) = 0 from photowalk_private.verifications));

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"b0200000-0000-4000-8000-000000000006","role":"authenticated","aal":"aal2"}';

select pg_temp.check_result('MFA administrator can read verification status', (select count(id) = 1 from photowalk_private.verifications where status = 'pending'));

select pg_temp.check_error('MFA administrator cannot directly read provider-session references', '42501', $$select session_ref from photowalk_private.verifications$$);

select pg_temp.check_result('MFA administrator cannot see synthetic events through base-table access', (select count(id) = 0 from photowalk_private.events));

select pg_temp.check_error('MFA administrator cannot make changes to their own role', '42501', $$select public.set_photowalk_role('b0200000-0000-4000-8000-000000000006','administrator',false)$$);

select pg_temp.check_result('MFA administrator can grant a role', public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','host',true));

select pg_temp.check_result('repeated role grant is idempotent', not public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','host',true));

select pg_temp.check_result('MFA administrator can revoke a role', public.set_photowalk_role('b0200000-0000-4000-8000-000000000002','host',false));

select pg_temp.check_result('two actual role changes are audited once each', (select count(*) = 2 from photowalk_private.audit_logs
  where actor_id = 'b0200000-0000-4000-8000-000000000006'
    and target_id = 'b0200000-0000-4000-8000-000000000002'
    and action in ('role.granted','role.revoked') and redacted_metadata = '{"role":"host"}'));

select pg_temp.check_error('MFA administrator cannot edit an audit entry through API privileges', '42501', $$update photowalk_private.audit_logs set action = 'tampered'$$);

reset role;
rollback;
