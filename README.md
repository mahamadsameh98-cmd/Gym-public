# GymReach

The customer side of GymReach: find gyms nearby, compare their plans, book a
membership and pay for it. This repo is the Flutter app. The screen designs come
from the HTML prototype (v13), which is reference only - nothing here wraps the
prototype.

Stage 2 is in: the whole booking journey runs on mock data. Home, gym profile,
plans, booking, payment, confirmation, my bookings, the member card and the
account screen all work, in both themes.

## What works today

* **Home** - location, search, filters, paid banners, offers, the gym list with
  live occupancy.
* **Gym profile** - rating, branches with address, distance, opening hours and
  occupancy, amenities, policies.
* **Plans** - daily, half-month, monthly and yearly, priced from the gym's own
  price list, with what each includes.
* **Booking** - four steps: plan, branch, start date (with places left), review.
* **Payment** - a clearly labelled demo checkout: a fake card form that stores
  and charges nothing, or pay at the gym.
* **Confirmation** - booking code, QR placeholder, what happens next.
* **My bookings** - current and past, with the code and QR on tap.
* **Membership card** and **account** - the member card, membership status,
  details, and the theme switch.

Everything is mock data. No network calls, no real money, no login yet.

## Two themes

`NightTokens` (dark) and `EmeraldTokens` (Midnight Emerald, light). The switch is
in the home header and in "حسابي"; both themes work on every screen.

## Run it

```
flutter pub get
flutter create --platforms=android .   # once: the android/ folder is not in git
flutter run
```

`flutter analyze` should be clean (no errors, no warnings).

To look at one screen on its own, without walking the whole journey:

```
flutter run -d chrome -t tool/preview.dart
# ?screen=gym&theme=emerald
```

## Builds

Every push to `main` builds a release APK and an app bundle in GitHub Actions and
uploads them as artifacts on the run page. The APK is debug-signed: it installs
on a phone, but Play will reject it until a real upload key exists.

## Code layout

`ARCHITECTURE.md` has the folder map, the one-data-layer rule, how to add a
screen, how to swap the mock for a real backend, and how to build and release.
Start there before changing anything.

## Status

* Stage 1 - skeleton, tokens, one data layer, home screen, CI. Done.
* Stage 2 - full booking journey on mock data, code organised for handover.
  Done.
* Next - a real backend, a real payment provider, and a real upload key.
