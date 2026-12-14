"use client";

export default function EventError({ reset }: { reset: () => void }) {
  return (
    <section className="directory-heading" role="alert">
      <h1>Events are temporarily unavailable</h1>
      <p>Please try again in a moment.</p>
      <button className="button-link" onClick={reset}>Try again</button>
    </section>
  );
}
