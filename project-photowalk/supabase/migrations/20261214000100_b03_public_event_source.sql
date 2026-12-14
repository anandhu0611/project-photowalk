-- Append the reviewed outbound fields to the existing RLS-protected projection.
grant select (source_url, registration_url, verified_at)
  on photowalk_private.external_sources to photowalk_public_reader;

create or replace view public.event_directory with (security_barrier = true) as
select events.id, events.slug, events.title, events.description, events.source_type::text,
  events.category_id, events.city_id, events.start_at, events.end_at, events.format,
  events.eligibility, events.free, events.published_at, sources.organiser_name,
  sources.source_url, sources.registration_url, sources.verified_at
from photowalk_private.events as events
left join photowalk_private.external_sources as sources on sources.event_id = events.id;
