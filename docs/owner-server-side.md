# Making owner mean something on the server

A note, not a plan we are building. Written 14 December 2026, at 2.0.50, because
the client-side owner is a review-build limit and someone has to decide whether
it should become a real permission before we spend a day on it.

## Where it stands today

- Owner is a record on one device (`lib/data/owner/owner_record.dart`), written
  once by `claimOwner` with the code the build was made with. It decides which
  screens that device shows. Nothing else.
- On the Firebase path the claim also needs a verified email, which is a
  client-side check on the account's own state. It is not a claim, and no server
  component sets one.
- `firestore.rules` protects one thing: `members/{uid}`, a member's own record,
  readable and writable only by that uid. There are no admin collections yet, so
  there is nothing server-side for owner to gate. A rule that is not written is a
  closed door, which is why the app can ship without one.
- Consequence: if the dashboard ever wrote to Firestore, the rules would refuse
  it for everyone, owner included. That is the safe failure. The unsafe version
  would be opening admin collections to any signed-in user to make the dashboard
  work, and that must not happen.

## The two ways to make owner real

**A custom claim** (`request.auth.token.owner == true`).

- Something trusted must set the claim: the Admin SDK, which needs a service
  account key. Cloud Functions need the Blaze plan (billing on the project); a
  one-off script run locally with the key does not, but the key then lives on
  someone's machine.
- The claim only shows up in the client after the ID token refreshes, so the app
  has to read it with `getIdTokenResult(true)` (firebase_auth 6.7.1) and re-check
  on sign-in, or the door appears a few minutes late.
- Rules then gate admin collections on `request.auth.token.owner == true`.
- The claim is invisible to the account holder and cannot be edited by them,
  which is the property we want.

**A server-owned document** (`owners/{uid}`, written by nobody in the app).

- Rules: `allow read: if request.auth != null && request.auth.uid == uid;` and
  `allow write: if false;`. The document is created by hand in the Firebase
  console, or by a script with the Admin SDK.
- Admin rules then ask `exists(/databases/$(database)/documents/owners/$(request.auth.uid))`.
- No billing change: a console write on the free plan is enough. Each `exists()`
  call is billed as a read once there is a bill at all.
- The document is a fact anyone with console access can change, which is the
  same trust level as the service account, so the difference is operational, not
  security.

Either way, one decision first: **who is allowed to grant owner**. With a
service account in play, whoever holds the key can make anyone owner. Today only
the person who built the APK can, by shipping a code.

## What the app side would change

1. `AuthService` gains one question: is this account the owner, asked of the
   server (claim or document), not of the device.
2. `Session.isOwner` becomes that answer. `owner_record.dart` and
   `claimOwner(code)` and the `OWNER_BOOTSTRAP` build flag are deleted. The
   «كود المالك» card goes with them.
3. The device record, if kept at all, becomes a hint that avoids a flash of the
   wrong screen. It never decides anything.
4. Every screen that shows owner-only data reads it through a rule that checks
   the same fact. A screen that only hides a button is not gated.

## What it would cost

- The console-document route: half a day, mostly rules plus the app check change,
  and one manual console write.
- The custom-claim route: a day, plus the Blaze plan and a service account key
  that has to be stored somewhere.
- Both need a test with a second account that must be refused, on a real install,
  because that is the case a client-side flag gets wrong.

## What it does not fix

Owner is not the only thing that would need the server. Bookings, codes and
payments are still invented locally (`ARCHITECTURE.md`, "the mock fakes on
purpose"). Gating a dashboard nobody can write to is ceremony until those move.
