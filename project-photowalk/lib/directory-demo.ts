import type { Choice, DirectoryEvent } from "./directory";

export const cities: Choice[] = [
  { id: "bengaluru", slug: "bengaluru", name: "Bengaluru" },
  { id: "kochi", slug: "kochi", name: "Kochi" },
  { id: "mumbai", slug: "mumbai", name: "Mumbai" },
  { id: "new-delhi", slug: "new-delhi", name: "New Delhi" },
];
export const categories: Choice[] = [
  { id: "exhibitions", slug: "exhibitions", name: "Exhibitions" },
  { id: "photowalks", slug: "photowalks", name: "Photowalks" },
  { id: "workshops", slug: "workshops", name: "Workshops" },
];

export function demoEvents(now = Date.now()): DirectoryEvent[] {
  const indiaDate = new Date(now + 19_800_000).toISOString().slice(0, 10);
  const indiaMidnight = Date.parse(indiaDate + "T00:00:00+05:30");
  const entries = [
    { slug: "fort-kochi-morning-light", title: "Fort Kochi in morning light", description: "Explore side streets and waterfront silhouettes in a slow-paced practice session for cameras and phones.", city_id: "kochi", category_id: "photowalks", source_type: "platform" },
    { slug: "mumbai-street-stories", title: "Mumbai street stories", description: "Look for small gestures and repeating shapes, then sequence your favourite frames into a short photo story.", city_id: "mumbai", category_id: "photowalks", source_type: "platform" },
    { slug: "delhi-frames-exhibition", title: "A city in twenty frames", description: "A sample exhibition exploring everyday textures, reflections and architecture across Delhi.", city_id: "new-delhi", category_id: "exhibitions", source_type: "external" },
    { slug: "kochi-light-and-shadow", title: "A study in light and shadow", description: "A hands-on workshop for practising exposure and finding strong compositions in changing light.", city_id: "kochi", category_id: "workshops", source_type: "platform" },
  ] as const;
  return entries.map((entry, index) => {
    const start = indiaMidnight + (index + 3) * 86_400_000 + [7, 9, 11, 16][index] * 3_600_000;
    return {
      ...entry, id: entry.slug, start_at: new Date(start).toISOString(),
      end_at: new Date(start + 7_200_000).toISOString(), format: "in_person", eligibility: "adults",
      organiser_name: entry.source_type === "external" ? "Sample exhibition organiser" : null,
      verified_at: null, source_url: null, registration_url: null,
    };
  });
}
