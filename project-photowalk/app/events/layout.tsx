import Link from "next/link";
import type { ReactNode } from "react";

export default function EventsLayout({ children }: { children: ReactNode }) {
  return (
    <>
      <a className="skip-link" href="#main">Skip to content</a>
      <header className="site-header">
        <div className="page-width header-content">
          <Link className="wordmark" href="/">Project Photowalk</Link>
          <nav aria-label="Main"><Link className="text-link" href="/events">Browse events</Link></nav>
        </div>
      </header>
      <main className="page-width directory-main grow" id="main" tabIndex={-1}>{children}</main>
      <footer className="site-footer"><div className="page-width">Project Photowalk</div></footer>
    </>
  );
}
