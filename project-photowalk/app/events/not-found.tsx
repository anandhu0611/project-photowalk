import Link from "next/link";

export default function EventNotFound() {
  return (
    <section className="directory-heading">
      <h1>Event unavailable</h1>
      <p>This listing may have ended or been removed.</p>
      <Link className="button-link" href="/events">Browse upcoming events</Link>
    </section>
  );
}
