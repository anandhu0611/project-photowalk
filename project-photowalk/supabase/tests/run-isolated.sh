#!/bin/bash
set -Eeuo pipefail
owner="$1"
cli="$2"
project="$3"
state="$4"
mode="$5"
compiled="${6:-}"
test_file="$project/supabase/tests/auth_boundaries.py"
[[ "$(id -u)" -eq 0 ]] || exit 2
[[ "$state" =~ ^/tmp/photowalk-b02\.[A-Za-z0-9]+$ ]] || exit 2
[[ "$owner" =~ ^[a-z_][a-z0-9_-]*$ && "$(id -u "$owner")" -ne 0 ]] || exit 2
[[ "$(stat -c '%U' "$state")" == "$owner" ]] || exit 2
[[ "$(ip -o link show | awk -F': ' '{print $2}')" == lo ]] || exit 2
ip link set dev lo up
cd "$project"
echo "Isolated Ubuntu network namespace: loopback only"
as_user() {
  /usr/sbin/runuser -u "$owner" -- /usr/bin/env SUPABASE_HOME="$state" DO_NOT_TRACK=1 SUPABASE_TELEMETRY_DISABLED=1 SUPABASE_AGENT=no "$@"
}
native() {
  as_user "$cli" --workdir "$project" "$@"
}
stack=b02-isolated
stack_ready=false
cleanup() {
  local result="$1"
  trap - EXIT
  if [[ ( "$mode" == http || "$mode" == directory ) && "$stack_ready" == true ]]; then
    if native db reset --stack "$stack" --no-seed >/dev/null 2>&1 && reference_checksum >/dev/null; then
      echo "Post-HTTP reset verified 0 stored fixtures and 94 reference rows"
    else
      echo "Post-HTTP cleanup could not be verified"
      result=1
    fi
  fi
  if ! native stack stop --stack "$stack" >/dev/null 2>&1; then
    echo "Supabase stack stop did not report success"
    if [[ $result == 0 ]]; then result=1; fi
  fi
  exit "$result"
}
reference_checksum() {
  local check_sql
  check_sql=$(cat <<'SQL'
with reference_rows as (
  select 'state' as kind, id, slug, name from public.states
  union all select 'city', id, slug, name from public.cities
  union all select 'category', id, slug, name from public.categories
), fixtures as (
  select count(*) from auth.users
  union all select count(*) from auth.sessions
  union all select count(*) from auth.mfa_factors
  union all select count(*) from photowalk_private.profiles
  union all select count(*) from photowalk_private.user_roles
  union all select count(*) from photowalk_private.verifications
  union all select count(*) from photowalk_private.consents
  union all select count(*) from photowalk_private.host_applications
  union all select count(*) from photowalk_private.hosts
  union all select count(*) from photowalk_private.events
  union all select count(*) from photowalk_private.external_sources
  union all select count(*) from photowalk_private.event_hosts
  union all select count(*) from photowalk_private.bookings
  union all select count(*) from photowalk_private.waitlists
  union all select count(*) from photowalk_private.attendance
  union all select count(*) from photowalk_private.reviews
  union all select count(*) from photowalk_private.reports
  union all select count(*) from photowalk_private.suspensions
  union all select count(*) from photowalk_private.moderation_actions
  union all select count(*) from photowalk_private.audit_logs
)
select count(*)::int as reference_count,
  md5(string_agg(kind || ':' || id || ':' || slug || ':' || name, '|' order by kind, id)) as checksum,
  (select sum(count)::int from fixtures) as fixtures
from reference_rows;
SQL
)
  native db query --stack "$stack" --output-format json "$check_sql" | python3 -c '
import json, sys
data = json.load(sys.stdin)
row = (data["rows"] if isinstance(data, dict) else data)[0]
assert row["reference_count"] == 94 and row["fixtures"] == 0, row
print(row["checksum"])
'
}
trap 'cleanup "$?"' EXIT
status=$(mktemp)
trap 'rc=$?; rm -f "$status"; cleanup "$rc"' EXIT
if ! native stack start --stack "$stack" --runtime native --frozen >"$status" 2>&1; then
  grep -Ei 'error|failed|unavailable|migration|lock|runtime|not found|resolve' "$status" | grep -Eiv 'secret|password|token|postgresql://|key:' || true
  exit 1
fi
stack_ready=true
grep -E 'Applying migration|Stack is ready|Starting local' "$status" | grep -Eiv 'secret|password|token|postgresql://|key:' || true
echo "Native Supabase started without a host-facing interface"
if [[ "$mode" == reset ]]; then
  signature=''
  for round in 1 2; do
    echo "Native Supabase reset $round"
    native db reset --stack "$stack" --no-seed
    native test db --stack "$stack" supabase/tests/database_foundation.test.sql
    row=$(reference_checksum)
    [[ -z "$signature" || "$signature" == "$row" ]] || exit 3
    signature="$row"
    echo "94 reference rows, matching checksum $signature; 0 stored fixtures"
  done
elif [[ "$mode" == http ]]; then
  native db reset --stack "$stack" --no-seed
  reference_checksum >/dev/null
  as_user /usr/bin/python3 -B "$test_file" "$cli" "$project" "$state" "$stack"
elif [[ "$mode" == directory ]]; then
  native db reset --stack "$stack" --no-seed
  reference_checksum >/dev/null
  native test db --stack "$stack" supabase/tests/database_foundation.test.sql
  native test db --stack "$stack" supabase/tests/public_event_directory.test.sql
  as_user "$state/node/bin/node" "$project/supabase/tests/directory_live.mjs" "$cli" "$project" "$state" "$stack" "$compiled"
else
  exit 2
fi
