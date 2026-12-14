import Link from "next/link";
import { readAppEnv } from "../lib/env";

export default async function Home() {
  const { demoMode } = readAppEnv(process.env);
  const formats = demoMode ? (await import("../lib/fixtures")).sampleFormats : [];

  return (
    <>
      <a className="skip-link" href="#main">Skip to content</a>
      <header className="site-header">
        <div className="page-width header-content">
          <Link className="wordmark" href="/">Project Photowalk</Link>
          <nav aria-label="Main">
            <Link className="text-link" href="/events">Browse events</Link>
          </nav>
        </div>
      </header>

      <main className="page-width grow" id="main" tabIndex={-1}>
        <section className="hero" aria-labelledby="intro-heading">
          <h1 id="intro-heading">Find your next<br className="hero-break" /> photo outing.</h1>
          <p>
            Project Photowalk is a community directory for photography experiences
            across India, for people using cameras or smartphones.
          </p>
          <Link className="button-link" href="/events">Browse events</Link>
        </section>

        <section className="preview" id="preview" aria-labelledby="preview-heading">
          <h2 id="preview-heading">{demoMode ? "Sample formats" : "Directory preview"}</h2>
          {demoMode ? (
            <>
              <p className="section-intro">Fictional examples for local testing.</p>
              <ul className="format-list" role="list">
                {formats.map((example) => (
                  <li className="format-card" key={example.format}>
                    <p className="format-name">{example.format}</p>
                    <h3>{example.title}</h3>
                    <p className="format-description">{example.description}</p>
                  </li>
                ))}
              </ul>
            </>
          ) : (
            <p className="section-intro">Sample content is turned off.</p>
          )}
        </section>
      </main>

      <footer className="site-footer">
        <div className="page-width">Project Photowalk · Local preview</div>
      </footer>
    </>
  );
}
