create schema photowalk_private;
revoke all on schema photowalk_private from public, anon, authenticated, service_role;

create type public.photowalk_role as enum ('photographer', 'host', 'moderator', 'administrator');
create type photowalk_private.event_source as enum ('platform', 'external');

create table public.states (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (btrim(name) <> ''),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  kind text not null check (kind in ('state', 'union_territory')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.cities (
  id uuid primary key default gen_random_uuid(),
  state_id uuid not null references public.states(id) on delete restrict,
  name text not null check (btrim(name) <> ''),
  slug text not null check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (state_id, slug)
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (btrim(name) <> ''),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table photowalk_private.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 80),
  city_id uuid references public.cities(id) on delete set null,
  bio text check (char_length(bio) <= 1000),
  avatar_key text,
  visibility text not null default 'private' check (visibility in ('private', 'public')),
  directory_approved_at timestamptz,
  age_declared_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table photowalk_private.user_roles (
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.photowalk_role not null,
  created_at timestamptz not null default now(),
  primary key (user_id, role)
);

create table photowalk_private.verifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  provider text not null check (btrim(provider) <> ''),
  session_ref text not null check (btrim(session_ref) <> ''),
  status text not null check (status in ('pending', 'passed', 'failed', 'revoked')),
  checked_at timestamptz,
  revoked_at timestamptz,
  retention_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, session_ref),
  check (status <> 'passed' or checked_at is not null),
  check ((status = 'revoked') = (revoked_at is not null)),
  check (revoked_at is null or checked_at is null or revoked_at >= checked_at)
);

create table photowalk_private.consents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  purpose text not null check (btrim(purpose) <> ''),
  policy_version text not null check (btrim(policy_version) <> ''),
  granted_at timestamptz not null default now(),
  withdrawn_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (withdrawn_at is null or withdrawn_at >= granted_at)
);
create unique index consents_one_active_version
  on photowalk_private.consents (user_id, purpose, policy_version)
  where withdrawn_at is null;

create table photowalk_private.host_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  evidence_private jsonb not null default '{}'::jsonb check (jsonb_typeof(evidence_private) = 'object'),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  reviewer_id uuid references auth.users(id) on delete set null,
  decision_reason text,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (status not in ('approved', 'rejected') or reviewed_at is not null)
);
create unique index host_applications_one_pending
  on photowalk_private.host_applications (user_id)
  where status = 'pending';

create table photowalk_private.hosts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending', 'approved', 'suspended')),
  probation_remaining smallint not null default 3 check (probation_remaining >= 0),
  public_slug text not null unique check (public_slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table photowalk_private.events (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  creator_id uuid not null references auth.users(id) on delete restrict,
  source_type photowalk_private.event_source not null,
  category_id uuid not null references public.categories(id) on delete restrict,
  city_id uuid references public.cities(id) on delete restrict,
  title text not null check (char_length(btrim(title)) between 1 and 200),
  description text not null check (btrim(description) <> ''),
  status text not null default 'draft'
    check (status in ('draft', 'in_review', 'published', 'postponed', 'cancelled', 'completed', 'archived')),
  start_at timestamptz not null,
  end_at timestamptz not null,
  capacity integer check (capacity > 0),
  minimum_capacity integer check (minimum_capacity > 0),
  format text not null check (format in ('in_person', 'online', 'hybrid')),
  eligibility text not null default 'adults' check (eligibility in ('adults', 'women_only')),
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
  cover_key text,
  published_at timestamptz,
  free boolean not null default true constraint events_free_only check (free),
  is_synthetic boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, source_type),
  check (end_at > start_at),
  check (format = 'online' or city_id is not null),
  check (source_type <> 'platform' or capacity is not null),
  check (minimum_capacity is null or (capacity is not null and minimum_capacity <= capacity)),
  check (status <> 'published' or published_at is not null)
);
create index events_status_start_city_idx on photowalk_private.events (status, start_at, city_id);
create index events_category_start_idx on photowalk_private.events (category_id, start_at);
create index events_city_idx on photowalk_private.events (city_id);
create index events_creator_idx on photowalk_private.events (creator_id);

create table photowalk_private.external_sources (
  event_id uuid primary key,
  source_type photowalk_private.event_source not null default 'external'
    constraint external_sources_external_only check (source_type = 'external'),
  source_url text not null check (source_url ~ '^https://[^[:space:]]+$'),
  registration_url text not null check (registration_url ~ '^https://[^[:space:]]+$'),
  organiser_name text not null check (btrim(organiser_name) <> ''),
  verified_at timestamptz,
  expires_at timestamptz,
  reviewer_id uuid references auth.users(id) on delete set null,
  permission_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (event_id, source_type) references photowalk_private.events(id, source_type)
    on update restrict on delete cascade,
  check ((verified_at is null) = (expires_at is null)),
  check (expires_at > verified_at)
);
create index external_sources_expiry_idx on photowalk_private.external_sources (expires_at);

create table photowalk_private.event_hosts (
  event_id uuid not null references photowalk_private.events(id) on delete cascade,
  user_id uuid not null references photowalk_private.hosts(user_id) on delete cascade,
  role text not null check (role in ('lead', 'co_host')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (event_id, user_id)
);
create index event_hosts_user_idx on photowalk_private.event_hosts (user_id);

create table photowalk_private.bookings (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null,
  event_source_type photowalk_private.event_source not null default 'platform'
    constraint bookings_platform_only check (event_source_type = 'platform'),
  user_id uuid not null references auth.users(id) on delete restrict,
  status text not null check (status in ('confirmed', 'waitlisted', 'cancelled')),
  confirmed_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (event_id, event_source_type) references photowalk_private.events(id, source_type)
    on update restrict on delete restrict,
  unique (event_id, user_id),
  check (status <> 'confirmed' or confirmed_at is not null),
  check ((status = 'cancelled') = (cancelled_at is not null)),
  check (cancelled_at is null or confirmed_at is null or cancelled_at >= confirmed_at)
);
create index bookings_event_status_idx on photowalk_private.bookings (event_id, status);
create index bookings_user_status_idx on photowalk_private.bookings (user_id, status);

create table photowalk_private.waitlists (
  booking_id uuid primary key references photowalk_private.bookings(id) on delete cascade,
  queued_at timestamptz not null default now(),
  offer_expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (offer_expires_at is null or offer_expires_at > queued_at)
);
create index waitlists_queue_idx on photowalk_private.waitlists (queued_at, booking_id);

create table photowalk_private.attendance (
  booking_id uuid primary key references photowalk_private.bookings(id) on delete cascade,
  code_digest bytea not null check (octet_length(code_digest) = 32),
  expires_at timestamptz not null,
  checked_in_at timestamptz,
  marked_by uuid references auth.users(id) on delete set null,
  fallback_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (booking_id, checked_in_at)
);

create table photowalk_private.reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique,
  attendance_checked_in_at timestamptz not null,
  rating smallint not null check (rating between 1 and 5),
  body text not null check (char_length(btrim(body)) between 1 and 3000),
  status text not null default 'pending' check (status in ('pending', 'published', 'removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (booking_id, attendance_checked_in_at)
    references photowalk_private.attendance(booking_id, checked_in_at) on update restrict on delete cascade
);

create table photowalk_private.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references auth.users(id) on delete set null,
  event_id uuid references photowalk_private.events(id) on delete set null,
  target_user_id uuid references auth.users(id) on delete set null,
  severity text not null check (severity in ('low', 'medium', 'high', 'critical')),
  status text not null default 'open' check (status in ('open', 'in_review', 'resolved', 'dismissed')),
  reason text not null check (btrim(reason) <> ''),
  evidence_private jsonb not null default '{}'::jsonb check (jsonb_typeof(evidence_private) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index reports_queue_idx on photowalk_private.reports (severity, status);
create index reports_reporter_idx on photowalk_private.reports (reporter_id);
create index reports_event_idx on photowalk_private.reports (event_id);
create index reports_target_user_idx on photowalk_private.reports (target_user_id);

create table photowalk_private.suspensions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  scope text not null check (btrim(scope) <> ''),
  start_at timestamptz not null default now(),
  end_at timestamptz,
  reason text not null check (btrim(reason) <> ''),
  status text not null default 'active' check (status in ('active', 'lifted', 'expired')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_at is null or end_at > start_at)
);
create index suspensions_subject_idx on photowalk_private.suspensions (user_id, status);

create table photowalk_private.moderation_actions (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  target_type text not null check (btrim(target_type) <> ''),
  target_id uuid not null,
  action text not null check (btrim(action) <> ''),
  reason text not null check (btrim(reason) <> ''),
  created_at timestamptz not null default now()
);
create index moderation_actions_target_idx
  on photowalk_private.moderation_actions (target_type, target_id, created_at);

create table photowalk_private.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (btrim(action) <> ''),
  target_type text not null check (btrim(target_type) <> ''),
  target_id uuid not null,
  redacted_metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(redacted_metadata) = 'object'),
  created_at timestamptz not null default now()
);
create index audit_logs_target_idx on photowalk_private.audit_logs (target_type, target_id, created_at);

create index profiles_city_idx on photowalk_private.profiles (city_id);
create index verifications_subject_idx on photowalk_private.verifications (user_id, status, checked_at desc);
create index consents_subject_idx on photowalk_private.consents (user_id);
create index host_applications_subject_idx on photowalk_private.host_applications (user_id);
create index host_applications_reviewer_idx on photowalk_private.host_applications (reviewer_id);
create index external_sources_reviewer_idx on photowalk_private.external_sources (reviewer_id);
create index attendance_marked_by_idx on photowalk_private.attendance (marked_by);
create index moderation_actions_actor_idx on photowalk_private.moderation_actions (actor_id);
create index audit_logs_actor_idx on photowalk_private.audit_logs (actor_id);

create function photowalk_private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end;
$$;

-- Cover every mutable B02 table and enable RLS before any API grants are made.
do $$
declare
  relation record;
begin
  for relation in
    select table_schema, table_name
    from information_schema.tables
    where table_type = 'BASE TABLE'
      and (table_schema = 'photowalk_private'
        or (table_schema = 'public' and table_name in ('states', 'cities', 'categories')))
  loop
    execute format('alter table %I.%I enable row level security', relation.table_schema, relation.table_name);
    if relation.table_name not in ('user_roles', 'moderation_actions', 'audit_logs') then
      execute format(
        'create trigger set_updated_at before update on %I.%I for each row execute function photowalk_private.touch_updated_at()',
        relation.table_schema, relation.table_name
      );
    end if;
  end loop;
end;
$$;

revoke all on public.states, public.cities, public.categories from public, anon, authenticated, service_role;
revoke all on all tables in schema photowalk_private from public, anon, authenticated, service_role;
revoke all on function photowalk_private.touch_updated_at() from public, anon, authenticated, service_role;
