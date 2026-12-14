export const formats = { in_person: "In person", online: "Online", hybrid: "Hybrid" } as const;
export type EventFormat = keyof typeof formats;
export type Choice = { id: string; name: string; slug: string };
export type DirectoryEvent = {
  id: string; slug: string; title: string; description: string;
  source_type: "platform" | "external"; city_id: string | null; category_id: string;
  start_at: string; end_at: string; format: EventFormat; eligibility: "adults" | "women_only";
  organiser_name: string | null; source_url: string | null; registration_url: string | null;
  verified_at: string | null;
};

type Query = Record<string, string | string[] | undefined>;
export const pageSize = 12;
export const lastPage = 1000;
export const slugPattern = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;

export function readFilters(query: Query) {
  const value = (key: string) => typeof query[key] === "string" ? query[key] : "";
  const date = value("date");
  const parsedDate = /^\d{4}-\d{2}-\d{2}$/.test(date) ? new Date(date + "T00:00:00Z") : null;
  const page = Number(value("page"));
  const format = value("format");
  return {
    q: value("q").slice(0, 80).replace(/[^\p{L}\p{N} -]/gu, " ").trim().replace(/\s+/g, " "),
    city: value("city").slice(0, 80),
    category: value("category").slice(0, 80),
    date: parsedDate && !Number.isNaN(+parsedDate) && parsedDate.toISOString().slice(0, 10) === date ? date : "",
    format: Object.hasOwn(formats, format) ? format as EventFormat : "",
    page: Number.isInteger(page) && page >= 1 && page <= lastPage ? page : 1,
  };
}
export type Filters = ReturnType<typeof readFilters>;

export function eventPage(filters: Filters, page: number) {
  const params = new URLSearchParams();
  for (const [key, value] of Object.entries({ ...filters, page })) {
    if (value && !(key === "page" && value === 1)) params.set(key, String(value));
  }
  return params.size ? "/events?" + params : "/events";
}

export function indiaDay(date: string) {
  const start = new Date(date + "T00:00:00+05:30");
  return [start.toISOString(), new Date(+start + 86_400_000).toISOString()] as const;
}

export function outboundUrl(value: string | null) {
  if (!value) return null;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && !url.username && !url.password ? url.href : null;
  } catch {
    return null;
  }
}

export function eventDate(value: string, time = false) {
  return new Intl.DateTimeFormat("en-IN", {
    dateStyle: "medium", ...(time ? { timeStyle: "short" as const } : {}), timeZone: "Asia/Kolkata",
  }).format(new Date(value));
}
