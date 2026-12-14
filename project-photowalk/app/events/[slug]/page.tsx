import Link from "next/link";
import { notFound } from "next/navigation";
import { eventDate, formats, outboundUrl } from "../../../lib/directory";
import { eventBySlug } from "../../../lib/directory-data";

export const dynamic = "force-dynamic";

export default async function EventPage({ params }: { params: Promise<{ slug: string }> }) {
  const detail = await eventBySlug((await params).slug);
  if (!detail) notFound();
  const { event, city, category, demo } = detail;
  const external = event.source_type === "external";
  const source = external && !demo ? outboundUrl(event.source_url) : null;
  const registration = external && !demo ? outboundUrl(event.registration_url) : null;

  return (
    <article className="event-detail">
      <Link className="text-link" href="/events">Back to events</Link>
      <div className="directory-heading">
        {category && <p className="format-name">{category}</p>}
        <h1>{event.title}</h1>
        {demo && <p className="sample-note">Fictional event for the local preview.</p>}
      </div>
      <dl className="event-facts">
        <div><dt>Starts</dt><dd><time dateTime={event.start_at}>{eventDate(event.start_at, true)}</time> IST</dd></div>
        <div><dt>Ends</dt><dd><time dateTime={event.end_at}>{eventDate(event.end_at, true)}</time> IST</dd></div>
        <div><dt>Format</dt><dd>{formats[event.format]}{city ? ` · ${city}` : ""}</dd></div>
        <div><dt>Cost</dt><dd>Free</dd></div>
        <div><dt>Eligibility</dt><dd>{event.eligibility === "women_only" ? "Women only · 18+" : "18+"}</dd></div>
        <div><dt>Listing source</dt><dd>{external ? event.organiser_name ?? "External organiser" : "Project Photowalk"}</dd></div>
      </dl>
      <section className="event-about" aria-labelledby="about-heading">
        <h2 id="about-heading">About this event</h2>
        <p>{event.description}</p>
      </section>
      {external && (
        <section className="event-about" aria-labelledby="external-heading">
          <h2 id="external-heading">External listing</h2>
          {event.verified_at && !demo && <p>Source checked <time dateTime={event.verified_at}>{eventDate(event.verified_at)}</time>.</p>}
          {source && <p><a className="text-link" href={source} rel="noreferrer">View the source listing</a></p>}
          {registration ? <p><a className="button-link" href={registration} rel="noreferrer">Continue to the organiser’s website</a></p> :
            <p>{demo ? "Sample listings have no registration link." : "Registration details are unavailable."}</p>}
        </section>
      )}
    </article>
  );
}
