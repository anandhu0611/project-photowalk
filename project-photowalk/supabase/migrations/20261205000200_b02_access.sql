-- API roles never inherit the view owner. It has no login or bypass privilege.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'photowalk_public_reader') then
    create role photowalk_public_reader nologin noinherit nosuperuser nocreatedb
      nocreaterole noreplication nobypassrls;
  end if;
  if exists (
    select 1 from pg_roles where rolname = 'photowalk_public_reader'
      and (rolcanlogin or rolinherit or rolsuper or rolcreatedb or rolcreaterole or rolreplication or rolbypassrls)
  ) or pg_has_role('anon', 'photowalk_public_reader', 'MEMBER')
    or pg_has_role('authenticated', 'photowalk_public_reader', 'MEMBER')
    or pg_has_role('service_role', 'photowalk_public_reader', 'MEMBER') then
    raise exception 'Unsafe ownership role for Photowalk public projections';
  end if;
end;
$$;
grant photowalk_public_reader to current_user;
grant usage on schema photowalk_private to authenticated, photowalk_public_reader;
grant usage, create on schema public to photowalk_public_reader;

create function photowalk_private.has_role(required_role public.photowalk_role)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from photowalk_private.user_roles
    where user_id = (select auth.uid()) and role = required_role
  );
$$;

create function photowalk_private.is_administrator()
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal' = 'aal2', false)
    and photowalk_private.has_role('administrator');
$$;

create function photowalk_private.is_review_staff()
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal' = 'aal2', false)
    and (photowalk_private.has_role('moderator') or photowalk_private.has_role('administrator'));
$$;

create function photowalk_private.is_approved_host()
returns boolean language sql stable security definer set search_path = ''
as $$
  select photowalk_private.has_role('host')
    and exists (
      select 1 from photowalk_private.hosts
      where user_id = (select auth.uid()) and status = 'approved'
    )
    and not exists (
      select 1 from photowalk_private.suspensions
      where user_id = (select auth.uid()) and status = 'active'
        and scope in ('all', 'hosting')
        and start_at <= statement_timestamp() and (end_at is null or end_at > statement_timestamp())
    );
$$;

revoke all on function photowalk_private.has_role(public.photowalk_role),
  photowalk_private.is_administrator(), photowalk_private.is_review_staff(),
  photowalk_private.is_approved_host() from public, anon, authenticated, service_role;
grant execute on function photowalk_private.is_administrator(),
  photowalk_private.is_review_staff(), photowalk_private.is_approved_host() to authenticated;

create function public.set_photowalk_role(
  target_user_id uuid,
  role_to_set public.photowalk_role,
  grant_role boolean
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  changed_count integer;
begin
  if actor is null or not photowalk_private.is_administrator() then
    raise exception using errcode = '42501', message = 'Administrator MFA required';
  end if;

  -- Check again after ordering concurrent role mutations.
  perform pg_advisory_xact_lock(20261205, 2);
  if not photowalk_private.is_administrator() or target_user_id = actor then
    raise exception using errcode = '42501', message = 'Role change not permitted';
  end if;
  if target_user_id is null or role_to_set is null or grant_role is null then
    raise exception using errcode = '22004', message = 'Role change inputs are required';
  end if;

  if grant_role then
    insert into photowalk_private.user_roles (user_id, role)
    values (target_user_id, role_to_set) on conflict do nothing;
  else
    delete from photowalk_private.user_roles
    where user_id = target_user_id and role = role_to_set;
  end if;
  get diagnostics changed_count = row_count;

  if changed_count > 0 then
    insert into photowalk_private.audit_logs (actor_id, action, target_type, target_id, redacted_metadata)
    values (actor, case when grant_role then 'role.granted' else 'role.revoked' end,
      'account', target_user_id, jsonb_build_object('role', role_to_set));
  end if;
  return changed_count > 0;
end;
$$;

revoke all on function public.set_photowalk_role(uuid, public.photowalk_role, boolean)
  from public, anon, authenticated, service_role;
grant execute on function public.set_photowalk_role(uuid, public.photowalk_role, boolean) to authenticated;

grant select on public.states, public.cities, public.categories to anon, authenticated;
create policy states_read on public.states for select to anon, authenticated using (true);
create policy cities_read on public.cities for select to anon, authenticated using (true);
create policy categories_read on public.categories for select to anon, authenticated using (true);

-- The directory views use an RLS-constrained owner with only column SELECT.
grant select (user_id, display_name, city_id, bio) on photowalk_private.profiles to photowalk_public_reader;
grant select (user_id, public_slug) on photowalk_private.hosts to photowalk_public_reader;
grant select (id, slug, source_type, category_id, city_id, title, description, start_at, end_at,
  format, eligibility, free, published_at) on photowalk_private.events to photowalk_public_reader;
grant select (event_id, organiser_name) on photowalk_private.external_sources to photowalk_public_reader;

create policy profiles_public_projection on photowalk_private.profiles for select to photowalk_public_reader
  using (visibility = 'public' and directory_approved_at <= statement_timestamp());
create policy hosts_public_projection on photowalk_private.hosts for select to photowalk_public_reader
  using (status = 'approved');
create policy external_sources_public_projection on photowalk_private.external_sources for select to photowalk_public_reader
  using (verified_at <= statement_timestamp() and expires_at > statement_timestamp());
create policy events_public_projection on photowalk_private.events for select to photowalk_public_reader
  using (
    not is_synthetic and status = 'published' and published_at <= statement_timestamp()
    and end_at > statement_timestamp()
    and (source_type = 'platform' or exists (
      select 1 from photowalk_private.external_sources where event_id = events.id
    ))
  );

create view public.profile_directory with (security_barrier = true) as
select display_name, city_id, bio from photowalk_private.profiles;

create view public.host_directory with (security_barrier = true) as
select hosts.public_slug, profiles.display_name, profiles.city_id, profiles.bio
from photowalk_private.hosts as hosts
join photowalk_private.profiles as profiles on profiles.user_id = hosts.user_id;

create view public.event_directory with (security_barrier = true) as
select events.id, events.slug, events.title, events.description, events.source_type::text,
  events.category_id, events.city_id, events.start_at, events.end_at, events.format,
  events.eligibility, events.free, events.published_at, sources.organiser_name
from photowalk_private.events as events
left join photowalk_private.external_sources as sources on sources.event_id = events.id;

revoke all on public.profile_directory, public.host_directory, public.event_directory
  from public, anon, authenticated, service_role;
grant select on public.profile_directory, public.host_directory, public.event_directory to anon, authenticated;
alter view public.profile_directory owner to photowalk_public_reader;
alter view public.host_directory owner to photowalk_public_reader;
alter view public.event_directory owner to photowalk_public_reader;
revoke create on schema public from photowalk_public_reader;

-- Direct API consumers use the public views, never the private schema.
-- Column GRANTs also protect evidence, tokens and digests from SQL callers as authenticated.
grant select (user_id, display_name, city_id, bio, avatar_key, visibility, age_declared_at, created_at, updated_at)
  on photowalk_private.profiles to authenticated;
grant select on photowalk_private.user_roles, photowalk_private.consents,
  photowalk_private.event_hosts, photowalk_private.audit_logs to authenticated;
grant select (id, user_id, provider, status, checked_at, revoked_at, retention_until)
  on photowalk_private.verifications to authenticated;
grant select (id, user_id, status, reviewed_at, created_at)
  on photowalk_private.host_applications to authenticated;
grant select (id, user_id, status, public_slug, probation_remaining)
  on photowalk_private.hosts to authenticated;
grant select (id, slug, creator_id, source_type, title, status, start_at, end_at, free)
  on photowalk_private.events to authenticated;
grant select (id, event_id, user_id, status, confirmed_at, cancelled_at, created_at)
  on photowalk_private.bookings to authenticated;
grant select (id, reporter_id, status, created_at)
  on photowalk_private.reports to authenticated;

create policy profiles_read_own on photowalk_private.profiles
  for select to authenticated using (user_id = (select auth.uid()));
create policy roles_read_own_or_admin on photowalk_private.user_roles
  for select to authenticated using (user_id = (select auth.uid()) or (select photowalk_private.is_administrator()));
create policy consents_read_own on photowalk_private.consents
  for select to authenticated using (user_id = (select auth.uid()));
create policy verifications_admin_status on photowalk_private.verifications
  for select to authenticated using ((select photowalk_private.is_administrator()));
create policy host_applications_status on photowalk_private.host_applications
  for select to authenticated using (user_id = (select auth.uid()) or (select photowalk_private.is_review_staff()));
create policy hosts_read_own_or_staff on photowalk_private.hosts
  for select to authenticated using (user_id = (select auth.uid()) or (select photowalk_private.is_review_staff()));
create policy event_hosts_read_assigned_or_staff on photowalk_private.event_hosts
  for select to authenticated using (
    (user_id = (select auth.uid()) and (select photowalk_private.is_approved_host()))
    or (select photowalk_private.is_review_staff())
  );
create policy events_read_assigned_or_admin on photowalk_private.events
  for select to authenticated using (
    not is_synthetic and (
      (select photowalk_private.is_administrator())
      or ((select photowalk_private.is_approved_host()) and exists (
        select 1 from photowalk_private.event_hosts
        where event_id = events.id and user_id = (select auth.uid())
      ))
    )
  );
create policy bookings_read_own on photowalk_private.bookings
  for select to authenticated using (user_id = (select auth.uid()));
create policy reports_status_own_or_staff on photowalk_private.reports
  for select to authenticated using (reporter_id = (select auth.uid()) or (select photowalk_private.is_review_staff()));
create policy audit_read_admin on photowalk_private.audit_logs
  for select to authenticated using ((select photowalk_private.is_administrator()));

create view public.my_profile with (security_invoker = true) as
select user_id, display_name, city_id, bio, avatar_key, visibility, age_declared_at, created_at, updated_at
from photowalk_private.profiles;

create view public.my_bookings with (security_invoker = true) as
select id, event_id, status, confirmed_at, cancelled_at, created_at
from photowalk_private.bookings;

create view public.my_consents with (security_invoker = true) as
select id, purpose, policy_version, granted_at, withdrawn_at
from photowalk_private.consents;

create view public.my_reports with (security_invoker = true) as
select id, status, created_at
from photowalk_private.reports where reporter_id = (select auth.uid());

create view public.my_event_assignments with (security_invoker = true) as
select event_id, role
from photowalk_private.event_hosts where user_id = (select auth.uid());

revoke all on public.my_profile, public.my_bookings, public.my_consents, public.my_reports,
  public.my_event_assignments from public, anon, authenticated, service_role;
grant select on public.my_profile, public.my_bookings, public.my_consents, public.my_reports,
  public.my_event_assignments to authenticated;
