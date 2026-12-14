import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { resolve } from "node:path";
import { randomUUID } from "node:crypto";
import console from "node:console";
import process from "node:process";
import { URL } from "node:url";

const [cli, project, state, stack, compiled] = process.argv.slice(2);
const interfaces = execFileSync("ip", ["-o", "link", "show"], { encoding: "utf8" });
assert.deepEqual(interfaces.trim().split("\n").map((line) => line.split(": ")[1]), ["lo"]);
assert.match(state, /^\/tmp\/photowalk-b02\.[A-Za-z0-9]+$/);

const status = JSON.parse(execFileSync(cli, [
  "--workdir", project, "stack", "status", "--stack", stack, "--output-format", "json",
], { encoding: "utf8" }));
assert.equal(status.runtime, "native");
const api = new URL(status.env.API_URL);
const db = new URL(status.env.DB_URL);
const listeners = execFileSync("ss", ["-H", "-ltn"], { encoding: "utf8" }).trim().split("\n")
  .map((line) => line.trim().split(/\s+/)[3]);
for (const endpoint of [api, db]) {
  assert.equal(endpoint.hostname, "127.0.0.1");
  assert.deepEqual(listeners.filter((address) => address.endsWith(":" + endpoint.port)),
    ["127.0.0.1:" + endpoint.port]);
}
process.env.NEXT_PUBLIC_SUPABASE_URL = api.origin;
process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY = status.env.PUBLISHABLE_KEY;
process.env.DEMO_MODE = "false";
assert.match(process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY, /^sb_publishable_/);

const lock = JSON.parse(readFileSync(resolve(project, "supabase/supabase.lock")));
const pin = lock.services.database.resolved;
const platform = "linux-" + process.arch.replace("x64", "amd64");
const psql = resolve(state, "cache/stack/slim-services/postgres", pin.upstreamVersion + "-r" + pin.revision,
  platform, pin.natives[platform].archive, "bin/psql");
function sql(statement) {
  return execFileSync(psql, [
    "-XAtq", "-v", "ON_ERROR_STOP=1", "-h", db.hostname, "-p", db.port,
    "-U", decodeURIComponent(db.username), "-d", db.pathname.slice(1),
  ], {
    input: statement, encoding: "utf8", stdio: ["pipe", "pipe", "pipe"],
    env: { ...process.env, PGPASSWORD: decodeURIComponent(db.password), PGSSLMODE: "disable" },
  }).trim();
}
const require = createRequire(import.meta.url);
const { listEvents, eventBySlug } = require(resolve(compiled, "directory-data.js"));
const { readFilters, outboundUrl } = require(resolve(compiled, "directory.js"));
const owner = randomUUID();
const records = [
  ["native-kochi-walk", "platform", "kochi", "published", 1],
  ["native-mumbai-walk", "platform", "mumbai", "published", 2],
  ["native-reviewed-exhibition", "external", "kochi", "published", 3],
  ["native-expired-review", "external", "kochi", "published", 4],
  ["native-unreviewed-source", "external", "kochi", "published", 5],
  ["native-draft-walk", "platform", "kochi", "draft", 6],
  ["native-ended-walk", "platform", "kochi", "published", -2],
  ["native-synthetic-stays-hidden", "platform", "kochi", "published", 7],
].map(([slug, source, city, status, day]) => ({ id: randomUUID(), slug, source, city, status, day }));
const values = records.map(({ id, slug, source, city, status, day }) =>
  "('" + [id, slug, source, city, status].join("','") + "'," + day + ")").join(",");
const verified = records[2];
const expired = records[3];
const unreviewed = records[4];
try {
  assert.equal(sql("select count(*) from photowalk_private.events"), "0");
  sql("insert into auth.users (id, aud, role, email) values ('" + owner +
      "','authenticated','authenticated','b03-isolated@fixture.example.invalid');");
  sql(`
    insert into photowalk_private.events
    (id,slug,creator_id,source_type,category_id,city_id,title,description,status,start_at,end_at,capacity,format,published_at,is_synthetic)
    select f.id::uuid,f.slug,'${owner}',f.source::photowalk_private.event_source,cat.id,city.id,
      '[SYNTHETIC] ' || f.slug,'Isolated directory acceptance fixture',f.status,
      now()+f.day*interval '1 day',now()+f.day*interval '1 day'+interval '2 hours',
      case when f.source='platform' then 5 else null end,'in_person',now(),true
    from (values ${values}) f(id,slug,source,city,status,day)
    join public.cities city on city.slug=f.city
    join public.categories cat on cat.slug=case when f.source='platform' then 'photowalks' else 'exhibitions' end;
    insert into photowalk_private.external_sources
      (event_id,source_url,registration_url,organiser_name,verified_at,expires_at)
    values
      ('${verified.id}','https://fixture.example.invalid/source','https://fixture.example.invalid/register','Synthetic organiser',now()-interval '1 day',now()+interval '7 days'),
      ('${expired.id}','https://fixture.example.invalid/source','https://fixture.example.invalid/register','Synthetic organiser',now()-interval '2 days',now()-interval '1 day'),
      ('${unreviewed.id}','https://fixture.example.invalid/source','https://fixture.example.invalid/register','Synthetic organiser',null,null);
  `);
  assert.deepEqual((await listEvents(readFilters({}))).rows, []);
  // Exercise published listing shapes only inside this disposable, loopback-only stack.
  sql("update photowalk_private.events set is_synthetic=false where slug like 'native-%' and slug <> 'native-synthetic-stays-hidden'");
  const all = await listEvents(readFilters({}));
  assert.equal(all.kind, "live");
  assert.deepEqual(all.rows.map((item) => item.slug), [records[0].slug, records[1].slug, verified.slug]);
  const kochi = all.cities.find((item) => item.slug === "kochi");
  const search = await listEvents(readFilters({ city: kochi.id, category: "photowalks", q: "kochi" }));
  assert.deepEqual(search.rows.map((item) => item.slug), [records[0].slug]);
  assert.deepEqual((await listEvents(readFilters({ city: kochi.id, format: "online" }))).rows, []);
  const detail = await eventBySlug(verified.slug);
  assert.equal(detail.demo, false);
  assert.equal(detail.event.organiser_name, "Synthetic organiser");
  assert.equal(outboundUrl(detail.event.source_url), "https://fixture.example.invalid/source");
  assert.equal(outboundUrl(detail.event.registration_url), "https://fixture.example.invalid/register");
  assert.ok(detail.event.verified_at);
  for (const hidden of records.slice(3)) assert.equal(await eventBySlug(hidden.slug), null);
  console.log("PASS real publishable-key PostgREST search, format filter, reviewed source detail, and hidden listing lookup");
} finally {
  sql("delete from photowalk_private.events where creator_id='" + owner + "'; delete from auth.users where id='" + owner + "';");
}
assert.equal(sql("select count(*) from photowalk_private.events"), "0");
assert.equal(sql("select count(*) from auth.users"), "0");
console.log("PASS no isolated B03 fixture rows persisted");
