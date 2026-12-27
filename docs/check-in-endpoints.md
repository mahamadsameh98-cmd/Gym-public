# Gym entry: what the backend has to provide before the card can show a code

The brief for the membership card says two things that decide the order of work:
a code in the QR must never be a bearer secret, and a visit is not successful
until the backend confirms it. It also says: if the backend cannot support that,
name the endpoints and the changes before building a simulated alternative.

So this is that list. Nothing on the card's access side is being built until
these exist, because a QR that opens a door on the client's word is worse than
no QR: it looks finished and grants entry to anyone who photographs it.

## What exists in the app today

- `Membership` (lib/models/membership.dart): id, member, gym, plan, status,
  start, exclusive end, visits, a hold. The status vocabulary is already there:
  active, expiring, frozen, overdue, expired, canceled, new member.
- The card screen shows the member's own record, the periods he paid for, and a
  subscription code he reads out at the desk.
- The gym's scanner (scan_member_screen) reads a member's code at reception.
- Visits are recorded as `Visit` rows and already drive the progress page.

What does not exist: any short-lived credential, any server-side validation of
one, and any record of a check-in that a client did not assert itself.

## The endpoints

All of them server-side, all of them authorised by the caller's own identity.
Names are a proposal; the shape is the requirement.

1. `POST /checkin/token`
   Called by the member's app. Returns `{token, expiresAt}`.
   - `token` is a signed, opaque string. It carries a membership id and a nonce
     and nothing else: no name, no phone, no photo, no permanent member id in
     clear text.
   - `expiresAt` is 30 to 60 seconds out. The app shows a countdown and asks for
     a new one; it never caches one past its life.
   - Refused when the membership is not currently eligible: expired, frozen,
     overdue, canceled, or not started. The refusal is the same for every
     reason to a caller who is not staff, so the endpoint cannot be used to
     probe someone else's membership.

2. `POST /checkin/validate`
   Called by gym staff, from the scanner.
   - Input: the scanned token, the branch the scanner belongs to.
   - The server verifies the signature, the expiry, that the token has not been
     used, that the membership is eligible now, and that the branch belongs to
     the gym that owns the membership. It answers with a decision and the
     member's display name for the reception screen, never with the member's
     private record.
   - A staff account may only validate memberships for its own gym and its own
     branches. That check is server-side, not a filter in the app.

3. `POST /checkin/record`
   Called once, by the server, as part of a successful validate: the visit is
   written with the token id, the branch, the time, and who validated it.
   - The token is marked used in the same transaction, so a photograph of a
     screen cannot be replayed.
   - A second scan inside the same visit window is refused as a duplicate and
     says so, rather than writing a second visit.

4. `GET /memberships/{id}/attendance?from=&to=`
   The member's own visits, backend-confirmed only, paginated, grouped by
   month. The card's history and the progress page read this and nothing else,
   so the two cannot disagree.

## Rules that have to hold

- No client-side validation counts. The app may show a countdown, but the
  decision is the server's answer.
- A token is single use, expires in under a minute, and dies with the
  membership's eligibility. Revoking a membership kills outstanding tokens.
- Attendance is written only by the server, only after validation. The app
  never creates a visit.
- Progress reads the same records. One successful check-in is one visit, in one
  place, counted once.
- Staff see a decision and a name. They do not see the member's record, his
  other gyms, or his payments.

## What changes in this repo when it is built

- `firestore.rules`: a `checkinTokens` collection the client cannot write, a
  `visits` collection the client cannot write, and staff reads scoped to their
  own gym.
- A callable function (or three) implementing the four endpoints above, with
  the token signing key held server-side.
- The card screen: the code becomes a countdown over a short-lived token, with
  a loading state, an error state, and a refusal that explains itself without
  revealing which rule failed.
- The scanner: shows the server's decision, not its own reading of the code.

## Decisions that are his, not mine

1. Offline reception: if the gym's connection drops, does entry fail closed
   (nobody gets in) or is there a staff override that is recorded as such?
   Both are defensible; they cost different things at 7am.
2. Who may validate: any staff account at the branch, or only a reception role?
3. How long a visit window suppresses a duplicate: one scan per day, or one per
   four hours?
4. Whether a booked trainer session counts as entry to the gym floor. The brief
   says a booking alone must not grant entry unless the business rules say so,
   so this is a rule he has to state.

## What I will not build while waiting

A QR that the app generates and the app validates. A "successful" check-in
written locally. A token that is really the member id with a timestamp on it.
Each of those passes a demo and fails a door.
