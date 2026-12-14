begin;
select '1..6';

insert into auth.users (id, aud, role, email)
values ('b0300000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'synthetic-b03@fixture.example.invalid');

insert into photowalk_private.events
  (id, slug, creator_id, source_type, category_id, title, description, status, start_at, end_at, format, published_at, is_synthetic)
select 'b0300000-0000-4000-8000-000000000002', 'synthetic-b03-external', 'b0300000-0000-4000-8000-000000000001',
  'external', id, '[SYNTHETIC] directory test', 'Fixture for the reviewed source policy',
  'published', now() + interval '1 day', now() + interval '2 days', 'online', now(), true
from public.categories where slug = 'photowalks';

insert into photowalk_private.external_sources
  (event_id, source_url, registration_url, organiser_name, verified_at, expires_at)
values ('b0300000-0000-4000-8000-000000000002', 'https://fixture.example.invalid/source',
  'https://fixture.example.invalid/register', 'SYNTHETIC', now() - interval '1 day', now() + interval '1 day');

select case when has_column_privilege('anon', 'public.event_directory', 'source_url', 'select')
  and has_column_privilege('anon', 'public.event_directory', 'registration_url', 'select')
  and has_column_privilege('anon', 'public.event_directory', 'verified_at', 'select')
  then 'ok 1 - anonymous directory may project only the added reviewed source fields'
  else 'not ok 1 - reviewed source fields missing from public directory' end;
select case when not has_column_privilege('anon', 'photowalk_private.external_sources', 'registration_url', 'select')
  and not has_column_privilege('photowalk_public_reader', 'photowalk_private.external_sources', 'reviewer_id', 'select')
  and not has_column_privilege('photowalk_public_reader', 'photowalk_private.external_sources', 'permission_note', 'select')
  then 'ok 2 - source base table and private review fields remain restricted'
  else 'not ok 2 - review fields or source base table exposed' end;

set local role photowalk_public_reader;
select case when count(*) = 1 and bool_and(verified_at is not null)
  then 'ok 3 - projection owner sees the reviewed current source'
  else 'not ok 3 - reviewed current source missing' end
from photowalk_private.external_sources where event_id = 'b0300000-0000-4000-8000-000000000002';

set local role anon;
select case when count(*) = 0 then 'ok 4 - reviewed synthetic event is hidden even by direct slug lookup'
  else 'not ok 4 - synthetic event visible' end
from public.event_directory where slug = 'synthetic-b03-external';
reset role;

update photowalk_private.external_sources set expires_at = now() - interval '1 minute'
where event_id = 'b0300000-0000-4000-8000-000000000002';
set local role photowalk_public_reader;
select case when count(*) = 0 then 'ok 5 - expired reviews hide the source before a join'
  else 'not ok 5 - expired source visible' end
from photowalk_private.external_sources where event_id = 'b0300000-0000-4000-8000-000000000002';
reset role;

update photowalk_private.external_sources set verified_at = null, expires_at = null
where event_id = 'b0300000-0000-4000-8000-000000000002';
set local role photowalk_public_reader;
select case when count(*) = 0 then 'ok 6 - unreviewed sources stay hidden'
  else 'not ok 6 - unreviewed source visible' end
from photowalk_private.external_sources where event_id = 'b0300000-0000-4000-8000-000000000002';
rollback;
