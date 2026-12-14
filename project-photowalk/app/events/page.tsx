import Link from "next/link";
import { eventDate, eventPage, formats, lastPage, readFilters } from "../../lib/directory";
import { listEvents } from "../../lib/directory-data";

export const metadata = { title: "Browse events | Project Photowalk" };
export const dynamic = "force-dynamic";

export default async function EventsPage({ searchParams }: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const filters = readFilters(await searchParams);
  const data = await listEvents(filters);
  const searching = Boolean(filters.q || filters.city || filters.category || filters.date || filters.format);

  return (
    <>
      <section className="directory-heading">
        <h1>Find a photography event</h1>
        {data.kind === "demo" && <p className="sample-note">Sample listings for the local preview.</p>}
      </section>
      <form className="directory-filters" action="/events" method="get" role="search" aria-label="Find events">
        <label>Search by title<input name="q" type="search" defaultValue={filters.q} maxLength={80} placeholder="Try morning light" /></label>
        <label>City<select name="city" defaultValue={filters.city}>
          <option value="">All cities</option>
          {data.cities.map((city) => <option key={city.id} value={city.id}>{city.name}</option>)}
        </select></label>
        <label>Category<select name="category" defaultValue={filters.category}>
          <option value="">All categories</option>
          {data.categories.map((category) => <option key={category.id} value={category.slug}>{category.name}</option>)}
        </select></label>
        <label>Date<input name="date" type="date" defaultValue={filters.date} /></label>
        <label>Format<select name="format" defaultValue={filters.format}>
          <option value="">All formats</option>
          {Object.entries(formats).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select></label>
        <div className="filter-actions">
          <button className="button-link" type="submit">Find events</button>
          {searching && <Link className="text-link" href="/events">Clear filters</Link>}
        </div>
      </form>

      <section className="event-results" aria-labelledby="results-heading">
        <h2 id="results-heading">{data.city ? `Upcoming in ${data.city.name}` : "Upcoming events"}</h2>
        {data.kind === "offline" ? (
          <div className="empty-events"><p>The event directory is currently unavailable.</p></div>
        ) : data.rows.length ? (
          <ul className="format-list event-list">
            {data.rows.map((event) => (
              <li key={event.id} className="format-card event-card">
                <p className="format-name">{data.categories.find((item) => item.id === event.category_id)?.name ?? formats[event.format]}</p>
                <h3><Link href={`/events/${event.slug}`}>{event.title}</Link></h3>
                <p className="event-meta">
                  <time dateTime={event.start_at}>{eventDate(event.start_at)}</time>
                  <span>{data.cities.find((item) => item.id === event.city_id)?.name ?? formats[event.format]}</span>
                </p>
                <p className="format-description">{event.description}</p>
                <p className="event-labels"><span>Free</span><span>{event.source_type === "external" ? "External organiser" : "Photowalk listing"}</span></p>
              </li>
            ))}
          </ul>
        ) : (
          <div className="empty-events">
            <h3>No matching events</h3>
            <p>{data.city ? `There are no upcoming listings matching your search in ${data.city.name}.` : "Try another city, category, date or search term."}</p>
            {searching && <Link className="text-link" href="/events">Browse all cities</Link>}
            {data.city && <details><summary>Interested in hosting?</summary><p>Host applications will open in a later release.</p></details>}
          </div>
        )}
        {(filters.page > 1 || (data.more && filters.page < lastPage)) && (
          <nav className="event-pagination" aria-label="Event results pages">
            {filters.page > 1 && <Link className="text-link" href={eventPage(filters, filters.page - 1)}>Previous page</Link>}
            <span>Page {filters.page}</span>
            {data.more && filters.page < lastPage && <Link className="text-link" href={eventPage(filters, filters.page + 1)}>Next page</Link>}
          </nav>
        )}
      </section>
    </>
  );
}
