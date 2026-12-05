"""Run the B02 HTTP and SQL boundary checks in a disposable loopback-only stack."""
import base64
import hmac
import json
import os
from pathlib import Path
from platform import machine
import re
import secrets
import subprocess
import sys
import time
from urllib.error import HTTPError
from urllib.parse import parse_qs, unquote, urlsplit
from urllib.request import Request, urlopen
from uuid import UUID, uuid4


class Checks:
    def __init__(self):
        self.count = 0

    def passed(self, name, actual, expected):
        if actual != expected:
            raise AssertionError(f"{name} failed")
        self.count += 1
        print(f"ok {self.count} - {name}", flush=True)


def sql_literal(value):
    return "'" + value.replace("'", "''") + "'"


def jwt_payload(token):
    payload = token.split(".")[1]
    return json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))


def totp(secret):
    counter = int(time.time()) // 30
    key = base64.b32decode(secret + "=" * (-len(secret) % 8), casefold=True)
    digest = hmac.digest(key, counter.to_bytes(8, "big"), "sha1")
    offset = digest[-1] & 15
    code = (int.from_bytes(digest[offset:offset + 4], "big") & 0x7FFFFFFF) % 1_000_000
    return f"{code:06d}"


class LocalStack:
    def __init__(self, exe, project, state, stack):
        interfaces = subprocess.check_output(["ip", "-o", "link", "show"], text=True)
        if [line.split(": ")[1] for line in interfaces.splitlines()] != ["lo"]:
            raise RuntimeError("This suite requires a network namespace containing only loopback.")
        if not re.fullmatch(r"/tmp/photowalk-b02\.[A-Za-z0-9]+", state):
            raise RuntimeError("Use the isolated temporary Photowalk state directory.")
        self.checks = Checks()
        self.cli_env = {**os.environ, "SUPABASE_HOME": state, "DO_NOT_TRACK": "1",
                        "SUPABASE_TELEMETRY_DISABLED": "1"}
        result = subprocess.run(
            [exe, "--workdir", project, "stack", "status", "--stack", stack, "--output-format", "json"],
            env=self.cli_env, capture_output=True, text=True, check=True,
        )
        status = json.loads(result.stdout)
        self.checks.passed("Supabase uses the native runtime", status["runtime"], "native")
        self.api = urlsplit(status["env"]["API_URL"])
        self.db = urlsplit(status["env"]["DB_URL"])
        listeners = subprocess.check_output(["ss", "-H", "-ltn"], text=True).splitlines()
        for label, url in (("API", self.api), ("SQL", self.db)):
            addresses = [line.split()[3] for line in listeners if line.split()[3].endswith(f":{url.port}")]
            self.checks.passed(f"{label} listens on loopback only", (url.hostname, addresses),
                               ("127.0.0.1", [f"127.0.0.1:{url.port}"]))
        self.anon = status["env"]["ANON_KEY"]
        self.service = status["env"]["SERVICE_ROLE_KEY"]
        engine = json.loads(Path(project, "supabase/supabase.lock").read_text(encoding="utf-8"))
        postgres = engine["services"]["database"]["resolved"]
        platform = {"x86_64": "linux-amd64", "aarch64": "linux-arm64"}[machine()]
        release = f"{postgres['upstreamVersion']}-r{postgres['revision']}"
        archive = postgres["natives"][platform]["archive"]
        client = Path(state, "cache/stack/slim-services/postgres", release, platform, archive, "bin/psql")
        if not client.is_file():
            raise RuntimeError("The pinned PostgreSQL client artifact is missing from the native cache.")
        self.client = str(client)
        self.db_env = {
            **self.cli_env, "PGPASSWORD": unquote(self.db.password),
            "PGSSLMODE": parse_qs(self.db.query).get("sslmode", ["disable"])[0],
        }

    def api_call(self, path, token=None, method="GET", data=None, schema=None, admin=False):
        if not path.startswith(("/auth/v1/", "/rest/v1/")):
            raise ValueError("Unexpected API path.")
        key = self.service if admin else self.anon
        headers = {"apikey": key, "Authorization": f"Bearer {token or key}"}
        if schema:
            headers["Accept-Profile"] = schema
        body = json.dumps(data).encode() if data is not None else None
        if body is not None:
            headers["Content-Type"] = "application/json"
        request = Request(f"http://127.0.0.1:{self.api.port}{path}", body, headers, method=method)
        try:
            with urlopen(request, timeout=60) as response:
                raw = response.read()
                return response.status, json.loads(raw) if raw else None
        except HTTPError as error:
            return error.code, None

    def response(self, name, path, token=None, method="GET", data=None, schema=None, admin=False,
                 expected=(200,)):
        status, body = self.api_call(path, token, method, data, schema, admin)
        self.checks.passed(f"{name} (HTTP {status})", status in expected, True)
        return body

    def sql(self, statement, token=None, error=None):
        if token:
            claims = sql_literal(json.dumps(jwt_payload(token)))
            statement = ("begin; set local role authenticated;"
                         f"set local request.jwt.claims = {claims};{statement}; rollback;")
        result = subprocess.run(
            [self.client, "-XAtq", "-v", "ON_ERROR_STOP=1", "-v", "VERBOSITY=verbose",
             "-h", "127.0.0.1", "-p", str(self.db.port), "-U", unquote(self.db.username),
             "-d", self.db.path.lstrip("/")],
            input=statement, text=True, env=self.db_env, capture_output=True,
        )
        if error:
            state = re.search(r"(?:ERROR|FATAL):\s+([0-9A-Z]{5}):", result.stderr)
            return state[1] if result.returncode and state else None
        if result.returncode:
            state = re.search(r"(?:ERROR|FATAL):\s+([0-9A-Z]{5}):", result.stderr)
            detail = result.stderr
            for value in (self.db.password, unquote(self.db.password), self.anon, self.service):
                if value:
                    detail = detail.replace(value, "[redacted]")
            detail = re.sub(r"eyJ[\w-]+\.[\w-]+\.[\w-]+", "[redacted JWT]", detail)
            raise RuntimeError(f"Local SQL failed with SQLSTATE {state[1] if state else 'unavailable'}: {detail.strip()}")
        return result.stdout.strip()

    def fixture_account(self, nickname, role):
        email = f"synthetic-b02-{nickname}-{secrets.token_hex(6)}@fixture.example.invalid"
        password = secrets.token_urlsafe(32)
        fixture = self.response(
            f"Created local synthetic {nickname}", "/auth/v1/admin/users", method="POST",
            data={"email": email, "password": password, "email_confirm": True,
                  "app_metadata": {"photowalk_test_fixture": True},
                  "user_metadata": {"role": "administrator"} if nickname == "photographer-a" else {}},
            admin=True, expected=(200, 201),
        )
        ident = str(UUID(fixture["id"]))
        self.sql(f"insert into photowalk_private.user_roles (user_id, role) values ('{ident}', '{role}');")
        session = self.response(f"{nickname} password sign-in", "/auth/v1/token?grant_type=password",
                                method="POST", data={"email": email, "password": password})
        self.confirm_session(nickname, ident, session["access_token"], "aal1")
        return ident, session["access_token"]

    def confirm_session(self, nickname, ident, token, aal):
        who = self.response(f"GoTrue validates {nickname} session", "/auth/v1/user", token)
        claims = jwt_payload(token)
        self.checks.passed(f"{nickname} has its expected signed {aal} identity",
                           (who["id"], claims["sub"], claims["aal"], claims["role"]),
                           (ident, ident, aal, "authenticated"))

    def elevate(self, nickname, ident, token):
        factor = self.response(f"{nickname} enrolls TOTP", "/auth/v1/factors", token, "POST",
                               {"factor_type": "totp", "friendly_name": "SYNTHETIC B02"})
        factor_id = str(UUID(factor["id"]))
        path = f"/auth/v1/factors/{factor_id}"
        if time.time() % 30 >= 26:
            time.sleep(30 - (time.time() % 30) + 1)
        challenge = self.response(f"{nickname} requests TOTP challenge", path + "/challenge", token,
                                  "POST", {})
        verified = self.response(f"{nickname} verifies TOTP challenge", path + "/verify", token,
                                  "POST", {"challenge_id": challenge["id"],
                                           "code": totp(factor["totp"]["secret"])})
        signed = verified["access_token"]
        self.confirm_session(nickname, ident, signed, "aal2")
        return signed


def seed(api, people):
    a, b, h1, h2 = [people[name][0] for name in ("photographer-a", "photographer-b", "host-a", "host-b")]
    platform, other, external, booking, booking_b = [str(uuid4()) for _ in range(5)]
    api.sql(f"""
      insert into photowalk_private.profiles (user_id,display_name,visibility,directory_approved_at) values
      ('{a}','[SYNTHETIC] Private A','private',null),
      ('{b}','[SYNTHETIC] Public but unapproved B','public',null),
      ('{h1}','[SYNTHETIC] Approved host A','public',now()),
      ('{h2}','[SYNTHETIC] Private host B','private',null);
      insert into photowalk_private.hosts (user_id,status,public_slug) values
      ('{h1}','approved','synthetic-http-host-a'),('{h2}','approved','synthetic-http-host-b');
      insert into photowalk_private.events
        (id,slug,creator_id,source_type,category_id,title,description,status,start_at,end_at,capacity,format,published_at,is_synthetic)
      select f.id::uuid,f.slug,f.creator::uuid,f.source::photowalk_private.event_source,
        (select id from public.categories where slug='photowalks'),
        '[SYNTHETIC] API event','Fixture for isolated HTTP verification','published',
        now()+interval '1 day',now()+interval '2 days',f.capacity,'online',now(),true
      from (values ('{platform}','synthetic-http-platform-a','{h1}','platform',8),
                   ('{other}','synthetic-http-platform-b','{h2}','platform',8),
                   ('{external}','synthetic-http-external','{h1}','external',null)) f(id,slug,creator,source,capacity);
      insert into photowalk_private.external_sources (event_id,source_url,registration_url,organiser_name,verified_at,expires_at)
        values ('{external}','https://fixture.example.invalid/source','https://fixture.example.invalid/rsvp',
                'SYNTHETIC',now()-interval '1 day',now()+interval '3 days');
      insert into photowalk_private.event_hosts (event_id,user_id,role)
        values ('{platform}','{h1}','lead'),('{other}','{h2}','lead');
      insert into photowalk_private.bookings (id,event_id,user_id,status,confirmed_at)
        values ('{booking}','{platform}','{a}','confirmed',now()),('{booking_b}','{other}','{b}','confirmed',now());
      insert into photowalk_private.verifications (user_id,provider,session_ref,status)
        values ('{a}','synthetic','synthetic-session-reference','pending');
      insert into photowalk_private.consents (user_id,purpose,policy_version)
        values ('{a}','synthetic-a','fixture-1'),('{b}','synthetic-b','fixture-1');
      insert into photowalk_private.reports (reporter_id,severity,reason,evidence_private)
        values ('{a}','medium','SYNTHETIC','{{"note":"synthetic evidence"}}');
      insert into photowalk_private.attendance (booking_id,code_digest,expires_at,checked_in_at,marked_by)
        values ('{booking}',decode(repeat('ab',32),'hex'),now()+interval '1 hour',now(),'{h1}');
    """)
    return platform, external, booking


def exercise(api):
    check = api.checks.passed
    people = {nickname: api.fixture_account(nickname, role) for nickname, role in (
        ("photographer-a", "photographer"), ("photographer-b", "photographer"),
        ("host-a", "host"), ("host-b", "host"),
        ("moderator", "moderator"), ("administrator", "administrator"),
    )}
    platform, external, booking = seed(api, people)
    a_id, a = people["photographer-a"]
    b_id, b = people["photographer-b"]
    _, host = people["host-a"]
    mod_id, mod = people["moderator"]
    admin_id, admin = people["administrator"]
    for route, count in (("states", 36), ("cities", 46), ("categories", 12)):
        rows = api.response(f"Anonymous {route} read", f"/rest/v1/{route}?select=id")
        check(f"Anonymous {route} contains {count} reference rows", len(rows), count)
    profiles = api.response("Anonymous profile directory", "/rest/v1/profile_directory?select=*")
    check("Profile projection hides private and unapproved data", profiles, [
        {"display_name": "[SYNTHETIC] Approved host A", "city_id": None, "bio": None},
    ])
    hosts = api.response("Anonymous host directory", "/rest/v1/host_directory?select=public_slug")
    check("Host projection hides privately listed hosts", hosts, [{"public_slug": "synthetic-http-host-a"}])
    check("Published synthetic events are hidden", api.response("Anonymous event directory", "/rest/v1/event_directory"), [])
    denied = (401, 403, 404, 406)
    for route in ("my_profile", "my_consents", "my_bookings", "my_reports", "my_event_assignments"):
        api.response(f"Anonymous access denied for {route}", "/rest/v1/" + route, expected=denied)
    for route in ("profiles", "bookings", "consents", "verifications", "reports", "attendance", "user_roles", "audit_logs"):
        api.response(f"Authenticated caller cannot select underlying {route} via public API",
                     "/rest/v1/" + route, a, expected=denied)
        api.response(f"Authenticated caller cannot select private schema for {route}",
                     "/rest/v1/" + route, a, schema="photowalk_private", expected=denied)
    api.response("Service role cannot publish the private schema through PostgREST",
                 "/rest/v1/profiles", admin=True, schema="photowalk_private", expected=denied)
    for ident, other, token in ((a_id, b_id, a), (b_id, a_id, b)):
        own = api.response("Signed photographer reads my_profile", "/rest/v1/my_profile?select=user_id", token)
        check("Security-invoker view returns just the caller profile", own, [{"user_id": ident}])
        cross = api.response("Signed photographer filters on another account",
                             f"/rest/v1/my_profile?select=user_id&user_id=eq.{other}", token)
        check("Removing the owner row filter is not possible from the API", cross, [])
    check("Only the caller consent is visible", api.response("Owner consent read",
          "/rest/v1/my_consents?select=purpose", a), [{"purpose": "synthetic-a"}])
    check("Only the caller booking is visible", api.response("Owner booking read",
          "/rest/v1/my_bookings?select=id", a), [{"id": booking}])
    check("Owner report projection contains only status metadata",
          len(api.response("Owner report read", "/rest/v1/my_reports?select=id,status,created_at", a)), 1)
    check("Other account gets an empty report view", api.response("Other account report read",
          "/rest/v1/my_reports", b), [])
    check("Approved host sees only its own assignment", api.response("Host assignment read",
          "/rest/v1/my_event_assignments?select=event_id,role", host), [{"event_id": platform, "role": "lead"}])
    check("Approved host sees no bookings belonging to photographers", api.response(
          "Host attempts access to the booking view", "/rest/v1/my_bookings", host), [])
    api.response("Reports do not expose the evidence column", "/rest/v1/my_reports?select=evidence_private", a,
                 expected=(400, 404))
    api.response("Public profile projection has no account identifier", "/rest/v1/profile_directory?select=user_id",
                 expected=(400, 404))
    api.response("Photographer cannot write a booking through PostgREST", "/rest/v1/bookings", a, "POST",
                 {"event_id": external}, expected=denied)

    rpc = "/rest/v1/rpc/set_photowalk_role"
    grant = {"target_user_id": b_id, "role_to_set": "host", "grant_role": True}
    api.response("Anonymous callers cannot execute the role RPC", rpc, method="POST", data=grant, expected=denied)
    check("Synthetic photographer token really carries forged role metadata",
          jwt_payload(a).get("user_metadata", {}).get("role"), "administrator")
    for token, label in ((a, "photographer with forged role metadata"), (host, "approved host"),
                         (mod, "moderator at AAL1"), (admin, "administrator without MFA")):
        api.response(f"{label} cannot grant roles", rpc, token, "POST", grant, expected=(403,))

    check("Direct profile table reads still enforce the actual photographer identity", api.sql(
        "select count(user_id) from photowalk_private.profiles", a), "1")
    check("Moderator without MFA cannot see private review metadata", api.sql(
        "select count(id) from photowalk_private.reports", mod), "0")
    check("Administrator without MFA cannot see verification status", api.sql(
        "select count(id) from photowalk_private.verifications", admin), "0")
    check("Other signed photographer cannot read the owner consent row", api.sql(
        f"select count(id) from photowalk_private.consents where user_id='{a_id}'", b), "0")
    check("Booked photographer has no direct attendance access", api.sql(
        "select code_digest from photowalk_private.attendance", a, error="42501"), "42501")
    check("Assigned host has no direct attendance access", api.sql(
        "select booking_id from photowalk_private.attendance", host, error="42501"), "42501")
    check("Direct role table insert cannot escalate a photographer", api.sql(
        f"insert into photowalk_private.user_roles(user_id,role) values ('{a_id}','administrator')",
        a, error="42501"), "42501")
    check("Direct database access rejects paid platform events", api.sql(
        f"update photowalk_private.events set free=false where id='{platform}';", error="23514"), "23514")
    check("Direct database access rejects paid external events", api.sql(
        f"update photowalk_private.events set free=false where id='{external}';", error="23514"), "23514")
    check("Direct database access rejects an external event booking", api.sql(
        f"insert into photowalk_private.bookings(event_id,user_id,status) values ('{external}','{a_id}','waitlisted');",
        error="23503"), "23503")

    mod = api.elevate("moderator", mod_id, mod)
    admin = api.elevate("administrator", admin_id, admin)
    api.response("Moderator at AAL2 cannot grant roles", rpc, mod, "POST", grant, expected=(403,))
    check("Moderator at AAL2 sees review metadata only", api.sql(
        "select count(id) from photowalk_private.reports", mod), "1")
    check("Moderator at AAL2 cannot read raw evidence", api.sql(
        "select evidence_private from photowalk_private.reports", mod, error="42501"), "42501")
    check("Moderator at AAL2 cannot read verification status", api.sql(
        "select count(id) from photowalk_private.verifications", mod), "0")
    check("Administrator at AAL2 sees verification status", api.sql(
        "select count(id) from photowalk_private.verifications where status='pending'", admin), "1")
    check("Administrator at AAL2 cannot read the raw provider session reference", api.sql(
        "select session_ref from photowalk_private.verifications", admin, error="42501"), "42501")
    check("Administrator at AAL2 cannot read attendance secrets", api.sql(
        "select code_digest from photowalk_private.attendance", admin, error="42501"), "42501")
    api.response("Administrator cannot revoke their own role", rpc, admin, "POST", {
        "target_user_id": admin_id, "role_to_set": "administrator", "grant_role": False,
    }, expected=(403,))
    check("Administrator at AAL2 can grant a role", api.response("Administrator grant RPC",
          rpc, admin, "POST", grant), True)
    check("Repeated administrator grant is idempotent", api.response("Repeat administrator grant RPC",
          rpc, admin, "POST", grant), False)
    check("Administrator at AAL2 can revoke a role", api.response("Administrator revoke RPC",
          rpc, admin, "POST", {**grant, "grant_role": False}), True)
    check("Only the two actual role changes were audited", api.sql(
        f"select count(id) from photowalk_private.audit_logs where actor_id='{admin_id}' and target_id='{b_id}'",
        admin), "2")


if __name__ == "__main__":
    local = LocalStack(*sys.argv[1:])
    local.checks.passed("Stack has no persisted Auth accounts before testing",
                        local.sql("select count(*) from auth.users"), "0")
    exercise(local)
    print(f"PASS: {local.checks.count} real-session, HTTP and direct SQL assertions.")
