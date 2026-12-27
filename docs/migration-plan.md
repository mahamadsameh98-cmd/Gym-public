# Moving the member app onto Firestore

Status: plan agreed with the owner on 17 December 2026. The catalogue rules are
written and tested (35/35 against the emulator). Nothing else of the migration
is built.

## The rule that holds the migration together

One data client stays. A Firestore implementation goes beside the mock one, and
a screen is either on the mock or on Firestore, never half of each. The list of
which screen is which lives in this file and is updated as screens move.

No screen is called migrated until it is proved against the emulator with a
real account writing and reading back, and then again after a fresh install
with the same login.

Security rules for a collection exist and are tested before anything of it is
deployed. A member must not read another member's log; a provider must not read
a member's training or nutrition.

## Collections

Per-member, keyed by the auth uid. Only he reads and writes; the rules key on
`request.auth.uid == uid`.

- `members/{uid}` — name, phone, memberCode, area, city, homeGymId, joinedAt.
- `memberships/{uid}` — gymId, planId, startsAt, endsAt, status, amount,
  paymentMethod, code. Written by the booking transaction or the gym.
- `visits/{visitId}` — memberId, gymId, startedAt, minutes, rating, note.
  Written by the gym's check-in.
- `workoutLogs/{uid}/days/{yyyy-mm-dd}` — member only, both directions.
- `nutritionLogs/{uid}/days/{yyyy-mm-dd}` — member only.
- `goals/{uid}` — weight and measurements.
- `points/{uid}` with `points/{uid}/ledger/{id}` — the gym may append an entry
  for a member it has a membership or visit with; nobody else.
- `referrals/{id}` — the status is written by the server, never by the client.
- `notifications/{uid}/items/{id}` — written by the server or a related gym;
  the member only flips `read`.

Shared catalogue, read by any signed-in member, written only by the owner of the
provider or the platform admin:

- `gyms/{gymId}` — name, specialties, rating (derived), dayPrice, monthPrice,
  badge, womenOnly, capacity, cancellation, `ownerUid`, `seed`.
- `gyms/{gymId}/branches/{branchId}` — name, address, lat, lng, hours.
- `gyms/{gymId}/plans/{planId}` — name, period, price, features.
- `coaches/{coachId}` — name, specialty, headline, bio, area, years, prices,
  tags, certificates, verified, lat, lng, `ownerUid`, `seed`.
- `reviews/{providerId}_{memberId}` — see below.

A seeded document carries `seed: true` and `ownerUid: null`. It stays true until
a real provider takes the document over, so a seeded gym can always be told from
a real one and the app stops inventing providers the day a real one registers.

Already on Firestore: `owners/{uid}`, `providerInvites/{uid}`, `applications`,
`ads`, `adStats`, `adTaps`.

## Reviews

One document per member per provider, and the id is the rule:
`reviews/{providerId}_{memberId}`. Rating the same provider again is an update
of that document, never a second row, so no amount of tapping can produce two
reviews from one member.

Fields: providerId, providerKind (gym or coach), memberId, memberName, stars,
note, createdAt, updatedAt. The display name stays because that is what other
members read, but the id is what identifies it.

The rules refuse a write unless the member has a relationship with the provider:
for a gym, a `memberships/{uid}` naming that gym or a `visits` document at it;
for a coach, a completed booking with him. They refuse a create when the document
already exists for that member, and they allow the member to update only his own
document, which is how editing a review works.

Every rating on a card, on «قريب منك» and on a profile is computed from these
documents and nothing else, so the three cannot disagree.

Until the migration, the same three rules are enforced in the device store: the
stored rating and review carry the member's id, rating again replaces his own,
and the button does not appear for a provider he has no relationship with.

## Order

1. The catalogue: gyms, branches, plans, coaches, as documents with `seed: true`.
   First because everything else points at it — a membership names a gymId, a
   booking names a gym and a plan, a visit names a gym, a review names a
   provider — and because moving it later would mean migrating the migration.
2. `members/{uid}` and «حسابي». The slice that lets him reinstall and still find
   himself in it.
3. Memberships, then bookings and visits.
4. Workout logs and progress.
5. Nutrition log.
6. Reviews, then points and referrals: they need the relationships above.
7. Notifications.
8. Chat is parked out of this pass. Device-side encryption and storing
   ciphertext on a server are different designs, and the second needs a key both
   people hold, which is a decision rather than a task. Chat stays device-local
   and this line is the record that it is a known gap.
