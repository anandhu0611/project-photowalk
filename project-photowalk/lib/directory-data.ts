import { readAppEnv } from "./env";
import { indiaDay, pageSize, slugPattern, type Choice, type DirectoryEvent, type Filters } from "./directory";

export function publicDirectorySettings(url?: string, key?: string) {
  if (!url && !key) return null;
  if (!url || !key || !/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)) {
    throw new Error("The public directory requires a Supabase URL and publishable key.");
  }
  const origin = new URL(url);
  const local = ["localhost", "127.0.0.1", "[::1]"].includes(origin.hostname);
  if ((origin.protocol !== "https:" && !(local && origin.protocol === "http:")) ||
      origin.username || origin.password || origin.pathname !== "/" || origin.search || origin.hash) {
    throw new Error("Invalid public directory origin.");
  }
  return { origin, key };
}

const eventColumns = "id,slug,title,description,source_type,city_id,category_id,start_at,end_at,format,eligibility,organiser_name,source_url,registration_url,verified_at";

async function directory() {
  if (readAppEnv(process.env).demoMode) {
    const { cities, categories, demoEvents } = await import("./directory-demo");
    return { kind: "demo" as const, cities, categories, events: demoEvents() };
  }
  const settings = publicDirectorySettings(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY);
  if (!settings) return { kind: "offline" as const, cities: [], categories: [] };
  const { origin, key } = settings;
  async function get<T>(relation: "cities" | "categories" | "event_directory", params: URLSearchParams): Promise<T[]> {
    const url = new URL("/rest/v1/" + relation, origin);
    url.search = params.toString();
    const response = await fetch(url, {
      headers: { apikey: key }, cache: "no-store", redirect: "error", signal: AbortSignal.timeout(5000),
    });
    if (!response.ok) throw new Error("The public directory could not be loaded.");
    const rows = await response.json();
    if (!Array.isArray(rows)) throw new Error("Invalid directory response.");
    return rows;
  }
  const referenceParams = new URLSearchParams({ select: "id,name,slug", order: "name.asc,id.asc" });
  const [cities, categories] = await Promise.all([get<Choice>("cities", referenceParams), get<Choice>("categories", referenceParams)]);
  return { kind: "live" as const, cities, categories, get };
}

export async function listEvents(filters: Filters) {
  const data = await directory();
  const city = data.cities.find((item) => item.id === filters.city);
  const category = data.categories.find((item) => item.slug === filters.category);
  const result = { kind: data.kind, cities: data.cities, categories: data.categories, city };
  if (data.kind === "offline" || (filters.city && !city) || (filters.category && !category)) {
    return { ...result, rows: [], more: false };
  }
  const offset = (filters.page - 1) * pageSize;
  const day = filters.date ? indiaDay(filters.date) : null;
  let rows: DirectoryEvent[];
  if (data.kind === "demo") {
    rows = data.events.filter((item) =>
      (!city || item.city_id === city.id) && (!category || item.category_id === category.id) &&
      (!filters.format || item.format === filters.format) &&
      (!filters.q || item.title.toLowerCase().includes(filters.q.toLowerCase())) &&
      (!day || (item.start_at >= day[0] && item.start_at < day[1])),
    ).slice(offset, offset + pageSize + 1);
  } else {
    const params = new URLSearchParams({
      select: eventColumns, order: "start_at.asc,id.asc", limit: String(pageSize + 1), offset: String(offset),
    });
    if (city) params.set("city_id", "eq." + city.id);
    if (category) params.set("category_id", "eq." + category.id);
    if (filters.format) params.set("format", "eq." + filters.format);
    if (filters.q) params.set("title", "ilike.*" + filters.q + "*");
    if (day) {
      params.append("start_at", "gte." + day[0]);
      params.append("start_at", "lt." + day[1]);
    }
    rows = await data.get<DirectoryEvent>("event_directory", params);
  }
  return { ...result, rows: rows.slice(0, pageSize), more: rows.length > pageSize };
}

export async function eventBySlug(slug: string) {
  if (slug.length > 160 || !slugPattern.test(slug)) return null;
  const data = await directory();
  if (data.kind === "offline") return null;
  const event = data.kind === "demo" ? data.events.find((item) => item.slug === slug) :
    (await data.get<DirectoryEvent>("event_directory", new URLSearchParams({
      select: eventColumns, slug: "eq." + slug, limit: "1",
    })))[0];
  return event ? {
    event, demo: data.kind === "demo",
    city: data.cities.find((item) => item.id === event.city_id)?.name,
    category: data.categories.find((item) => item.id === event.category_id)?.name,
  } : null;
}
