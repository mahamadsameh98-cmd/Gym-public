# GymReach: how the app is put together

This is the customer app: find a gym, see its plans, book a membership and pay
for it. Everything the screens show comes from one data layer, and every colour
comes from one token set. This document is the map for whoever takes the code
over.

## The folder map

```
lib/
  main.dart                 entry point: runApp(GymReachApp())
  app.dart                  the app root: theme tokens, the ApiClient, MaterialApp
  app_shell.dart            the four tabs, the bottom bar, and AppTabs
  theme/
    tokens.dart             AppTokens + NightTokens + EmeraldTokens (every colour)
    app_theme.dart          TokensScope, buildAppTheme, AppText
  models/                   typed models, no Flutter imports
    gym.dart                Gym, GymBranch, Amenity, GymProfile
    plan.dart               Plan, PlanPeriod, PlanOffer, GymPrices
    booking.dart            Booking, BookingRequest, BookingDraft, PaymentMethod
    membership.dart         Membership, MembershipStatus
    member.dart             Member
  data/
    api_client.dart         the ApiClient interface + the payload types it returns
    mock_api_client.dart    the in-memory implementation used today
  util/
    format.dart             money and date formatters (egp, fullDate, dateRange)
  widgets/                  shared UI, used by more than one feature
    app_button.dart         AppButton (primary / secondary / ghost)
    surface_card.dart       SurfaceCard, KeyValueRow
    screen_header.dart      ScreenHeader, SectionHeader
    tag.dart                Tag, MiniLabel
    bottom_nav.dart         AppBottomNav
    qr_placeholder.dart     QrPlaceholder (drawn, not scannable yet)
  features/                 one folder per feature
    home/                   the discovery screen
    gym_profile/            gym page + widgets/ (amenity grid, branch card)
    plans/                  plan list + widgets/ (plan card)
    booking/                the 4 step flow: plan, branch, date, review
    payment/                payment options + widgets/ (demo card form)
    confirmation/           booking code and what happens next
    bookings/               my bookings: current and past
    membership_card/        "كارتي": the member card
    account/                "حسابي": details, theme switch, demo note
tool/
  preview.dart              design preview harness, not part of the app
```

Two rules keep the shape of the code:

1. A feature folder may import from `models/`, `data/`, `theme/`, `util/` and
   `widgets/`. It may **not** import another feature's screen. Journeys move
   forward with `Navigator.push`, so a screen only needs the id of the thing it
   opens (a `gymId`, a `planId`), never the other screen's widgets.
2. Anything used by two features lives in `widgets/`, not copied between them.

## The app's vocabulary

Two objects, two names, and no third usage. Every screen, every dialog and
every API label uses these words for these things:

| The thing | The word | What you do to it |
| --- | --- | --- |
| A gym membership a member buys | **اشتراك** | يشتري اشتراك, يجدد الاشتراك, يلغي الاشتراك before it starts, ينهي الاشتراك after it starts, يوقف الاشتراك مؤقتًا |
| A single session with a coach | **حصة** | يحجز حصة, يلغي حصة |

So `حجز` belongs to a session, never to a membership. A member who has not
started his membership yet does not have a booking, he has an اشتراك he can
still cancel; once it starts, the same اشتراك is what he ends. The screen is
`اشتراكاتي`, its rows are اشتراكات, and the link under a row says
`إلغاء الاشتراك`.

The same rule reaches the data layer's labels: `Booking` in the code is a
membership purchase and reads as an اشتراك on screen; the coach session flow is
where `حصة` appears. If a new screen needs a word for a third thing, add it to
this table rather than borrowing one of these.

## The one data layer rule

Every screen talks to `ApiClient` (in `lib/data/api_client.dart`) and to nothing
else. There is no HTTP client inside a widget, no JSON parsing in a screen, and
no screen that knows `MockApiClient` exists.

Why it matters: when the real backend arrives, the work is one new class plus
one line in `app.dart`. Not one change per screen. It also means the mock and
the server return the same shapes, so a screen built against the mock does not
break the day the server turns on.

`ApiClient` today:

| method | returns | used by |
| --- | --- | --- |
| `homeFeed()` | `HomeFeed` (gyms, banners, offers, member, membership) | home, card, account |
| `gyms({query})` | `List<Gym>` | home |
| `gym(id)` | `Gym?` | plans |
| `gymProfile(id)` | `GymProfile` (branches, amenities, policies) | gym profile, booking |
| `plans(id)` | `List<Plan>` | (kept for the gym panel) |
| `planOffers(id)` | `List<PlanOffer>` (plan + price + note) | plans, gym profile, booking |
| `startDates(gym, branch, plan)` | `List<StartDateOption>` | booking |
| `createBooking(request)` | `Booking` | payment |
| `bookings(memberId)` | `List<Booking>` | my bookings |
| `cancelBooking(id)` | `Booking` | (wired for the cancel button) |
| `currentMember()` | `Member` | bookings |
| `membership(memberId)` | `Membership?` | card |
| `subscribe(gym, plan)` | `Membership` | (kept from stage 1) |

Prices are never computed in a widget. The gym sets its price list, the data
layer turns it into `PlanOffer`s, and the screens print what they are given.
That way a pricing change is a backend change.

## How to add a new screen

1. Create `lib/features/<name>/<name>_screen.dart`.
2. Take `ApiClient` as a constructor parameter (and any ids you need), load
   with a `FutureBuilder`, and handle three states: loading, error, data.
3. Read colours only through `TokensScope.of(context)` and text styles through
   `AppText`. No `Color(0x...)` literals, no `Colors.grey`. If a colour is
   missing, add it to `AppTokens` and to both token sets; that is the only
   place colours are defined.
4. Build with the shared widgets: `ScreenHeader`, `SectionHeader`,
   `SurfaceCard`, `KeyValueRow`, `AppButton`, `Tag`.
5. If the screen needs new data, add a method to `ApiClient` **and** implement
   it in `MockApiClient`. The analyzer will tell you if you forget.
6. If it is a tab, add it in `app_shell.dart` and in `AppBottomNav`. If it is a
   journey step, push it with `Navigator.push` from the screen before it.
7. Add it to `tool/preview.dart` so it can be screenshotted on its own:
   `flutter run -d chrome -t tool/preview.dart` then open
   `?screen=<name>&theme=night` or `theme=emerald`.
8. Run `flutter analyze`. It should report no errors and no warnings.

## How to swap the mock for a real backend

1. Write `class HttpApiClient implements ApiClient` in `lib/data/`, using the
   HTTP client of your choice. Return the same models.
2. Change one line in `lib/app.dart`:
   `final ApiClient _api = MockApiClient();` → `final ApiClient _api = HttpApiClient(baseUrl: ...);`
3. Delete `mock_api_client.dart` when nothing references it (or keep it for
   tests and previews; `tool/preview.dart` uses it deliberately).

Nothing else changes. If a payload needs a new field, add it to the model with
a default so the mock and the server can differ for a while without breaking
screens.

Two things the mock fakes on purpose, and the real backend must replace:

* **Booking codes and QR.** `MockApiClient.createBooking` invents a code and
  `Booking.qrPayload` is a plain string. The backend should issue the code and
  sign the payload; `QrPlaceholder` then gets swapped for a real QR library.
* **Session.** The screens read the member from the session now; see the two
  seams below for what replaces the mock.

## Who is the platform owner

Owner is **not an address**. An address typed into a sign-in form proves nothing
about who is typing it, and a list of addresses compiled into the app can be read
out of the APK, so neither can be the door.

The owner is a **record on the device**, written once:

* `lib/data/owner/owner_record.dart` holds one value, the owner's address, in
  SharedPreferences under `gymreach.owner.v1`. Nothing else writes it.
* It is written by `claimOwner(code)` only, and only when the code matches the
  one the build was made with (`--dart-define=OWNER_BOOTSTRAP`, read through
  `lib/data/demo_flags.dart`). A build made with no code has no owner door at
  all, which is how every handover after the first one ships.
* The claim happens on حسابي, in the «كود المالك» card, and it only appears
  while the build carries a code and the account is not yet the owner.
* On the Firebase path the claim also requires a verified email, so an
  unverified signup cannot take the door.
* `Session.isOwner` is derived from that record, never from the address. The
  seed account, the demo address and the demo password grant nothing. The
  session record on disk no longer carries an owner flag, so editing it cannot
  make an owner.

**This is still client-side, and it is a review-build limit.** It decides which
screens this device shows. It is not a permission the backend enforces: see
`docs/owner-server-side.md` for what that would take. Nothing about the owner
should be treated as authority over data until that note is done.

## Signing back in, and the reset flow

Two things sit on top of the auth seam, both of them because the build has no
server.

**Canonical addresses.** `canonicalEmail()` in `lib/data/auth/auth_service.dart`
is the only place an address becomes an identity: trimmed and lower-cased.
Sign-up, sign-in, the account store and the owner allowlist all call it, so they
cannot disagree about which account an address belongs to. An account created
as `member@example.com` signs in as `member@example.com`.

**An address with no account on this device is told so.** Signing in with an
address that has no record answers "الإيميل ده مش متسجل" instead of "wrong
password". There is no server here, so those are different facts and the member
needs the true one; the old one-message rule protected against account
enumeration, which means nothing on a device that holds the accounts itself.

**No address mints itself an account any more.** Builds up to 2.0.48 created an
account for an owner address on its first sign-in, to get past a real lockout
from before 2.0.7. That also meant any eight-character password typed against
one of those addresses became that account's password and opened the admin, so
it is gone: the address has to have an account made by signing up with it, and
the owner role is claimed separately with the build's code (see above).

**نسيت الباسورد** asks for the address, then for a code and a new password
(`lib/features/auth/password_reset_screen.dart`). Nothing can send an email from
this build, so `MockAuthService.requestPasswordReset` returns the code and the
screen shows it in a box labelled "كود المراجعة", saying in words that the code
appears here instead of in an inbox. No screen ever claims an email was sent
when none was. A reset on an address with no account creates one, owner flag
included when the address is on the allowlist.

**What a real reset needs.** Firebase Auth (Email/Password) can send a real
reset message, but it sends a **link**, not a six-digit code: `sendPasswordResetEmail`
delivers a link to `ActionCodeSettings`, and a code flow needs a Cloud Function
with a custom SMTP sender. Either way the credential moves to Firebase: sign-in
and sign-up become `signInWithEmailAndPassword` / `createUserWithEmailAndPassword`,
the local `StoredAccount` store goes, and the session becomes a Firebase user.
Keeping the app's local records attached means deriving the member id from the
address (as now) rather than from the Firebase uid, or the seeded member data
would look empty to the same person.

## The auth seam

**Known limitation, and it must not ship as it is:** `StoredAccount` keeps the
member's password on the device in plain form, in `shared_preferences`. That is
acceptable only because this build has no server and nobody's real password is
in it. A password never belongs on a device. The day a backend exists,
`MockAuthService` and `StoredAccount` both go, the server holds the credential,
and the device keeps only a session token.

Two smaller consequences of the same stand-in, for whoever replaces it:
- the owner role is decided in the app, by address, plus the demo account. A
  real server grants roles; the app must never decide who is an admin;
- signing out clears the session but not the stored accounts, so a member who
  signed out can sign back in. That is the intended behaviour of a local
  account store and the wrong behaviour for a shared device, which is another
  reason it is temporary.



`lib/data/auth/auth_service.dart` is the whole contract. A screen never talks to
storage or to the network about identity; it calls this and listens to `changes`.

```dart
abstract class AuthService {
  Stream<Session?> get changes;          // current session, and every change
  Future<Session?> current();            // what a cold start needs
  Future<Session> signUp({name, email, password, city, area});
  Future<Session> signIn({email, password});
  Future<Session> signInWithGoogle();
  Future<void> signOut();
}
```

`Session` carries `memberId`, `email`, `name` and `isOwner`. Everyone signs up as
an ordinary member: `signUp` never accepts a role, and `isOwner` is set on our
side (the seeded account has it, a new sign up never does). Provider status is
not a role either; it comes from the application the admin approves, and the
dashboard it opens is chosen from that, not from the session.

`MockAuthService` enforces the rules a server would, so the screens are written
against real behaviour rather than an always-succeeds mock:

* the email must look like an email and must be unique;
* the password is at least 8 characters;
* a wrong password and an unknown email fail with the same message, so the form
  cannot be used to discover which addresses exist;
* the session survives a restart and sign out clears it.

What the server has to provide:

| Call | Request | Response |
| --- | --- | --- |
| sign up | `POST /auth/signup` `{name, email, password, city, area}` | `201 {token, member}` or `409 {error: "email_taken"}` |
| sign in | `POST /auth/login` `{email, password}` | `200 {token, member}` or `401 {error: "bad_credentials"}` |
| refresh | `POST /auth/refresh` with the refresh token | `200 {token}` |
| sign out | `POST /auth/logout` | `204` |
| who am I | `GET /auth/me` | `200 {member}` |

The token is kept in secure storage, never in `shared_preferences`. `isOwner` and
provider status are server fields on `member`, never client-set.

## Google sign in

`AuthService.signInWithGoogle()` is the whole of it. The app calls it and listens
to `changes`; it never touches a token, a client ID or the Google SDK directly.
The mock resolves to a demo session so the app can be walked end to end before
Google Cloud exists.

What the real implementation does, once the client ID exists:

1. Show Google's consent screen (the `google_sign_in` package, or the platform
   one-tap sheet on Android).
2. Receive an ID token.
3. `POST /auth/google` `{id_token}` and let the **server** verify the token's
   signature, audience and expiry against our client ID. The app never decides
   who the member is.

What Google Cloud has to supply before any of that can be switched on:

| Item | Where it goes | Why it is needed |
| --- | --- | --- |
| Web/Android OAuth client ID | the sign-in call, and the server's audience check | the token is minted for one client ID; the server rejects any other |
| The release keystore's SHA-1 | the Android OAuth client in Google Cloud | Android mints the token against the app's signing certificate, so the SHA-1 of the keystore the APK is signed with has to be registered |
| The debug keystore's SHA-1 | a second Android OAuth client | local builds sign with the debug key and would otherwise get `DEVELOPER_ERROR` |
| Consent screen details | Google Cloud | app name, support email and the privacy policy URL Google requires |

The package name is fixed at `com.gymreach.gym_reach` (it is what Google matches
the Android client against), and the APK is signed with the test keystore for now,
so the SHA-1 registered in Google Cloud has to be that test keystore's, not the
one a Play Store upload will eventually use. Both can be registered at once; each
gets its own OAuth client.

The client ID is not a secret: it is safe in the app and in this repository. The
client **secret** is not, and nothing in the app should ever hold one.

## Free and premium

The app is free to browse and book; the follow-up layer is premium. The line is
one enum, `lib/data/entitlements/entitlements.dart`, and nothing else in the app
decides it.

| Free | Premium |
| --- | --- |
| gyms nearby, the map, search and filters | measurements |
| gym, coach and nutritionist profiles | weight and progress |
| offers | the training plan and set logging |
| booking | the calorie ring and meals |
| | monthly reports |
| | chat |

A screen asks `Entitlements.allows(Feature.x)` through `ApiClient.entitlements()`
and is **refused** when the answer is no, rather than not existing. `EntitlementGate`
does the asking and draws the locked state, so moving a feature from one column to
the other is one `premium:` flag, with no change in any screen.

The entitlement is computed from a set of `Grant`s, not from an `isPremium`
boolean, so a second way of earning the same access can be added without touching
a screen:

* `Grant.premium` is the app's own subscription;
* `Grant.providerSubscription` exists for the open question of whether a provider
  subscription includes the premium layer. Whichever way that is answered, it is
  one line: add the grant to `Entitlements._premiumGrants` and every screen
  follows.

This gate is independent of the provider subscription gate. A nutrition
subscription opens the nutrition plan and its intake; it does not open the
tracking layer unless the answer above says it does.

In this build the unlock action calls `GrantSource.activateGrant` on the mock.
The real one starts a purchase through `PaymentService` once the gateway is
chosen; the server is the only thing that can know whether the member paid, so
the app will only ever read the grants back.

## The sync seam

`lib/data/sync/sync_engine.dart`. Local storage is the source of truth; sync is
what carries the small stuff to the server and back.

```dart
abstract class SyncEngine {
  ValueListenable<SyncStatus> get status;   // idle, syncing, synced, offline, failed
  void markChanged(String collection, String id);
  Future<void> syncNow();
  void start();
  void stop();
}
```

Rules the mock already follows, and the server side must too:

* **Only what changed.** A change is recorded as a collection and an id. The push
  carries those ids and the changed fields, never a whole table.
* **No images, no heavy payloads.** Photos and certificates are uploaded by their
  own call and referenced by id; the sync push carries the reference.
* **A cadence, not a stream.** `start()` pushes on an interval, and `syncNow()`
  is the manual push behind pull-to-refresh. Nothing pushes on every keystroke.
* **The state is visible.** `SyncStatus.label` is what the app shows, including
  offline and failed, in the member's own words.
* **Local wins on the device it was written on.** A record changed locally keeps
  its local `updatedAt`; the server rejects an older write with `409` and the
  engine re-pulls that record.

What the server has to provide:

| Call | Request | Response |
| --- | --- | --- |
| push | `POST /sync` `{since, changes: [{collection, id, updatedAt, fields}]}` | `200 {accepted: [ids], conflicts: [{collection, id, server}]}` |
| pull | `GET /sync?since=<cursor>` | `200 {changes: [...], cursor}` |
| upload | `POST /media` (one file, signed URL) | `201 {id}` |

A conflict is resolved by pulling the server copy and letting the member see it,
not by silently overwriting either side. `MockSyncEngine` can be told to fail
every Nth push (`failEvery`), which is how the failure state is reviewed without
unplugging anything.

## The sign-in gate

The app opens on the gate when `AuthService.current()` is null: sign in, sign up,
and a one-screen onboarding that asks only what the product uses (name, city,
area, goal). Nothing else is asked at sign up. The demo role switch lives in
settings and is a review tool; it never appears on the auth screen.

## Payments

The payment screen is a demo and says so in three places: the banner at the top
of the screen, the note on the "pay online" option, and the receipt line on the
confirmation. It sends only the last four digits of the card, and nothing is
stored or charged. When a payment provider is connected, the card form goes
away and `createBooking` gains a payment intent.

## The two themes

`NightTokens` (dark) and `EmeraldTokens` ("Midnight Emerald", light) implement
the same `AppTokens` interface. The active set is held in `app.dart` and can be
switched at runtime from the home header or from "حسابي". A screen that uses
tokens only is correct in both themes without any conditional code; if you find
yourself writing `if (brightness == light)`, add a token instead.

## Build and release

The repo holds source only: there is no `android/` folder in git.

* Every push to `main` runs `.github/workflows/build.yml`, which sets up Flutter
  (stable), runs `flutter analyze`, scaffolds the Android platform with
  `flutter create --platforms=android`, then builds a release APK and an app
  bundle. Both are uploaded as artifacts on the run page.
* Locally: `flutter pub get`, `flutter analyze`, then
  `flutter create --platforms=android .` once, and `flutter build apk --release`.
* The APK is signed with the debug key, which installs on a phone but is
  rejected by Play. A real release needs an upload key and a keystore in CI
  secrets; that is the first thing to set up before a store submission.
* Package id: `com.gymreach.gym_reach`.

## Design preview

`tool/preview.dart` renders a single screen against the mock data layer, which
is how the screenshots in the repo were made:

```
flutter build web -t tool/preview.dart
python3 -m http.server 8099 --directory build/web
# then open ?screen=gym&theme=emerald
```

Screens: `home`, `gym`, `plans`, `booking`, `booking-branch`, `booking-date`,
`payment`, `confirmation`, `bookings`, `card`, `account`. Themes: `night`,
`emerald`.


## Offline exercise library

The starter catalogue has 12 reviewed entries, sourced from the JSON metadata in
[Free Exercise DB, pinned revision](https://github.com/yuhonas/free-exercise-db/commit/c8b21064cd8f2f36263125e21edb98eab00286b6).
Only source ID, original name, equipment and muscle fields are copied. Egyptian
Arabic names, steps and common mistakes were written for GymReach. Source text
metadata is distributed under [The Unlicense](https://github.com/yuhonas/free-exercise-db/blob/main/LICENSE.md),
with a bundled copy and an in-app credits page. The upstream maintainer could not
confirm the origin or rights for the photos, so no images or upstream media URLs
are included. No MuscleWiki subscription, API key, backend, or network access is
needed. Library entries do not change workouts or count as activity. Expand the
catalogue only after checking the provenance of each new asset and reviewing the
Arabic instructions. No third-party endorsement is implied.


## Local role workbench and notification inbox

Each app role opens a separate inbox, with a read state stored in local device
preferences. Gym booking confirm/cancel and coach confirm/cancel/complete are
written from their state changes; membership and ad expiry notices are derived
from current eligible booking/ad records on inbox reads. Inbox history persists,
but the demo bookings/coach appointment source and reception writes still live in
this process and are not authoritative across devices. This is not push. No
request notice is synthesized for an immediately confirmed booking. No overdue
invoice is inferred from an expired provider plan; payment notices need real
invoice records. Foreground UI scopes are not server authorization. Production
needs authenticated role/branch checks, durable appointments, attendance and
billing, an event outbox, stable dedupe keys, and a delivery service using device
tokens and explicit OS permission. Device-local notices are not a reminder or a
way to reach a member when the app is closed.

Reception searches records that already have a booking at that gym; the state
change rechecks gym, date, cancellation and same-day duplicates. The gym's today
view distinguishes check-ins from currently inside, which cannot be measured
without a real checkout record. No no-show is inferred without a time slot and a
policy. The admin search reads known device records; it never grants extra role
access. Coach cancellation in this review flow changes appointment state only:
no refund, settlement or charge is attempted.


## Foreground guided workout

The timer uses monotonic elapsed time only while the app and player route are
foreground/current. Backgrounding pauses it, returning requires a manual resume,
and popping/disposal stops timers and audio. The app plays our bundled short tone
and requests platform vibration at transitions; mute/DND and hardware/settings
remain device-controlled. This is not an OS alarm. Existing sets/reps mode is
separate. One result per player run is stored for the launching member on the
device. Stopped sessions remain in the history but do not increase the completed
count; reaching the end must include at least one naturally finished movement to
count. The weekly training card reads the same history. Audio/vibration must be
checked on physical Android hardware before release.


## Revenue display gate

The app has no real settlement ledger. Remove simulated revenue totals from
all ordinary dashboards and from their data contracts. The platform, gyms,
and provider views state that real collections/invoices are not available.
When a settlement integration is wired, derive revenue from its source ledger,
not from booking prices, demo receipts, or fixture amounts. Never use a zero
amount to imply a ledger was read when billing was not connected.

## Groups and referral review scope

Groups use a device-local, serialized mock store with signed-in actor and scope
checks at the data action boundary. Only platform owners create platform groups;
a locally invited gym/coach needs an explicit owner grant for their gym/client
scope. Premium is required for discovery and join requests, not for moderators
performing their duties. Group owners can designate an approved member as local
moderator; platform owners can suspend groups. This is not real multi-device
identity, authorization, membership, or provider approval. It must move to an
authenticated backend and use approved provider/capability records there.

Referral codes are generated once per canonical local account and persisted in
preferences. Existing app installs can route the `gymreach://invite` link to
prefill the signup form; a user can also type the code on first signup. A valid
referred signup records one platform test point for the inviter, independent of
gym points. No award is triggered by copying/sharing a link or attending a visit.
The same normalized email cannot qualify twice on one device. Production needs
server-issued unique codes, verified HTTPS/deferred links, and a transaction that
creates the account, referral and unique ledger event together. Local preferences
cannot enforce identity or prevent duplicate awards after reinstall or across
phones. No live prize, class redemption, participating-gym commitment or funds.

Gym-owned points rules are a separate local settings draft. An enabled reward
has a positive point cost and at least one limit: days, admissions, or both. A
reward with days requires a start choice; a reward with both ends at the first
limit reached. No expiry is invented before an issuer and start policy exist.
For a first-admission start, any deadline to activate an unused pass remains a
separate policy decision. These settings do not alter platform class/weekly pass
rules, do not spend points, and do not create wallet or scan events.
