import { afterEach, describe, expect, it, vi } from "vitest";
import { eventPage, indiaDay, outboundUrl, readFilters } from "./directory";
import { eventBySlug, listEvents, publicDirectorySettings } from "./directory-data";

afterEach(() => {
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
});

describe("event filters", () => {
  it("normalizes wildcard input and rejects invalid dates and pages", () => {
    expect(readFilters({ q: "  Light*,_% street  ", date: "2026-02-31", page: "-2" }))
      .toMatchObject({ q: "Light street", date: "", page: 1 });
    expect(indiaDay("2026-12-14")).toEqual(["2026-12-13T18:30:00.000Z", "2026-12-14T18:30:00.000Z"]);
    expect(eventPage(readFilters({ city: "kochi", format: "in_person" }), 2))
      .toBe("/events?city=kochi&format=in_person&page=2");
  });

  it("permits only credential-free HTTPS outbound links", () => {
    expect(outboundUrl("javascript:alert(1)")).toBeNull();
    expect(outboundUrl("https://user@example.com")).toBeNull();
    expect(outboundUrl("https://example.com/register")).toBe("https://example.com/register");
  });
});

describe("public directory access", () => {
  it("requires a publishable key and a trusted transport", () => {
    expect(() => publicDirectorySettings("https://example.com", "sb_secret_example")).toThrow();
    expect(() => publicDirectorySettings("http://example.com", "sb_publishable_example")).toThrow();
    expect(() => publicDirectorySettings("https://example.com/path", "sb_publishable_example")).toThrow();
    expect(publicDirectorySettings("http://127.0.0.1:54321", "sb_publishable_example")?.origin.port).toBe("54321");
  });

  it("filters fictional listings only in demo mode and returns empty cities", async () => {
    vi.stubEnv("DEMO_MODE", "true");
    expect((await listEvents(readFilters({ city: "kochi", category: "photowalks" }))).rows)
      .toMatchObject([{ slug: "fort-kochi-morning-light" }]);
    expect((await listEvents(readFilters({ city: "bengaluru" }))).rows).toEqual([]);
    expect(await eventBySlug("unpublished-event")).toBeNull();
    expect(await eventBySlug("delhi-frames-exhibition")).toMatchObject({
      demo: true, event: { source_type: "external", registration_url: null },
    });
  });

  it("uses only approved projections with server-side filters and fresh reads", async () => {
    vi.stubEnv("DEMO_MODE", "false");
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "https://example.com");
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", "sb_publishable_example");
    const fetcher = vi.fn(async (url: URL) => Response.json(url.pathname.endsWith("/cities")
      ? [{ id: "city-id", name: "Kochi", slug: "kochi" }]
      : url.pathname.endsWith("/categories") ? [{ id: "category-id", name: "Photowalks", slug: "photowalks" }] : []));
    vi.stubGlobal("fetch", fetcher);
    expect((await listEvents(readFilters({ city: "city-id", category: "photowalks", q: "light", date: "2026-12-14" }))).rows)
      .toEqual([]);
    const [url, options] = fetcher.mock.calls.find(([url]) => url.pathname.endsWith("/event_directory"))! as unknown as [URL, RequestInit];
    expect(url.searchParams.get("city_id")).toBe("eq.city-id");
    expect(url.searchParams.get("category_id")).toBe("eq.category-id");
    expect(url.searchParams.get("title")).toBe("ilike.*light*");
    expect(url.searchParams.getAll("start_at")).toHaveLength(2);
    expect(options).toMatchObject({ headers: { apikey: "sb_publishable_example" }, cache: "no-store", redirect: "error" });
    expect(await eventBySlug("expired-event")).toBeNull();
    expect(fetcher.mock.calls.every(([endpoint]) => ["/rest/v1/cities", "/rest/v1/categories", "/rest/v1/event_directory"].includes(endpoint.pathname))).toBe(true);
  });
});
