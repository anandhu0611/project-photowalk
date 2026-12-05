# Release acceptance criteria
| ID | Given / when / then |
|---|---|
| A01 | Visitor searches a city/category → only published matching events shown; no signup forced |
| A02 | Empty city → alert/host CTA and no fake events |
| A03 | External listing → clear source, free status, verified date, outbound link; RSVP endpoint rejects it |
| A04 | Draft/expired listing → not in upcoming public search; direct access follows archive policy |
| A05 | Under-18 declaration → platform registration/booking blocked; no claim of independently verified age |
| A06 | OTP wrong/expired or throttled → no session; generic errors |
| A07 | Missing/failed/revoked liveness → server rejects booking even with forged client status |
| A08 | Two users claim last seat concurrently → exactly one confirmed; other waitlisted |
| A09 | Repeated identical booking request → one booking; no duplicated notifications |
| A10 | Cancellation → oldest eligible waitlist offer processed once; capacity preserved |
| A11 | Unapproved host tries publish → rejected; probation violations rejected |
| A12 | Unassigned host requests roster/check-in → denied; legitimate check-in audited |
| A13 | Nonattendee reviews → rejected; attended user gets one review |
| A14 | Private profile or attendance queried by unrelated user → denied; no phone/selfie exposure |
| A15 | Women-only event → eligibility notice and declaration before booking; no facial gender inference |
| A16 | Report submitted → receipt, restricted queue, audit decision and appeal path |
| A17 | Admin without required role/MFA → denied privileged action |
| A18 | Provider outage → fail closed for verification, clear retry/support; mock forbidden in prod |
| A19 | Instagram personal account → manual link works; no claim of automatic import |
| A20 | OAuth disconnect → token removed and imported data handled per policy |
| A21 | Mobile keyboard navigation, focus and contrast → accessibility checks pass agreed scope |
| A22 | Production config → no secret in client bundle, no paid flow, no demo listings |
| A23 | Deletion request → recorded and processed according to approved retention/legal hold |
| A24 | Event cancelled/rescheduled → attendees notified once and status accurately displayed |
