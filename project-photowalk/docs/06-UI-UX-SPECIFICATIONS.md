# UI and UX
## Public routes
/ home; /events search; /events/[slug] detail; /cities/[slug]; /categories/[slug]; /hosts/[slug]; /communities/[slug] (1C); /host/apply; /help; /safety; /legal/*.
## Authenticated routes
/account/profile, /account/privacy, /bookings, /saved (1C), /messages, /host/events, /host/events/new, /host/events/[id]/manage, /admin/*.
## Components
Header, city selector, category chips, event card (source type, date, city, free, availability), filter drawer, event detail, eligibility notice, verification dialog, RSVP confirmation, waitlist state, report form, admin queues. Mobile bottom navigation optional after participation launch. Use standard semantic HTML and real buttons/links.
## States
Loading skeleton, empty city with alert/host CTA, no results with clear filters, sold out with waitlist, expired/cancelled event with clear banner, external outbound warning, verification pending/failed, retry and support, offline/error state. Keep exact meeting point visible only according to host policy; public venue summary remains discoverable. No public attendee list by default.
## Event fields by category
All: title, description, source, organiser, free declaration, start/end or deadline, format, city/online, eligibility, accessibility, rules. Walk/tour: route, terrain, distance, group minimum, emergency plan. Workshop: syllabus, mentor, equipment. Competition: submission rules, deadline, rights terms, external submission link initially. Exhibition/festival: venue and hours. Online: platform and access instructions released appropriately. Validate required fields per category.
