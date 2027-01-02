/// Demo-only switches, kept in one place and off the production path.
///
/// [demoOpenPremium] opens every Premium surface to every account in this demo
/// build so staff can show the product without anyone paying. It is not a
/// purchase, it creates no subscription, and it ends when this flag is turned
/// off: there is no auto-conversion and no charge.
/// On only when a build asks for it:
/// `--dart-define=DEMO_PREMIUM=true`. The ordinary build does not inherit it.
const bool demoOpenPremium =
    bool.fromEnvironment('DEMO_PREMIUM', defaultValue: false);

/// Whether what the app shows is sample data rather than the gym's own records.
///
/// On today because the app still talks to [MockApiClient] (lib/app.dart): every
/// gym, branch, price and booking on screen is invented, and nothing is charged.
/// The account screen prints that plainly. When the backend replaces the mock
/// client this becomes `false` and the note goes with it, so the app never
/// claims real records are fake or the other way round.
const bool demoData = bool.fromEnvironment('DEMO_DATA', defaultValue: true);

/// Whether the gyms come from the database rather than from memory.
///
/// One switch per area, not one for the whole app: the gyms, their pages and
/// their prices move first, and every other screen keeps working on the demo
/// data until its own switch flips. A single global switch would empty half the
/// app the day the first area moved, and an empty screen reads as a broken app
/// rather than as work in progress.
/// On only when a build asks for it: `--dart-define=FIRESTORE_GYMS=true`.
const bool firestoreGyms =
    bool.fromEnvironment('FIRESTORE_GYMS', defaultValue: false);

/// Whether a member's own checkout shows the platform's cut.
///
/// Off by default, and on only when a build asks for it:
/// `--dart-define=MEMBER_FEE_BREAKDOWN=true`. Whether the buyer sees the
/// platform's commission is the owner's commercial decision, not the app's, so
/// until he answers the member sees the total and what they are buying. The
/// gym's own view and the admin view keep the full breakdown either way.
const bool memberFeeBreakdown =
    bool.fromEnvironment('MEMBER_FEE_BREAKDOWN', defaultValue: false);

const String demoPremiumNote =
    'نسخة عرض: كل المزايا مفتوحة مؤقتًا للعرض، ومفيش اشتراك مدفوع ولا دفع حقيقي.';

/// Whether premium is gated in this build.
///
/// Off. Premium is in the code and switched off: every account opens every
/// screen, no screen carries a «المدفوعة» label, and no screen says a feature
/// needs unlocking. The gate, the badge and the paywall stay in the code behind
/// this one flag, so switching premium on later is a build flag rather than a
/// rewrite. On only when a build asks for it:
/// `--dart-define=PREMIUM_GATES=true`.
const bool premiumGatesOn =
    bool.fromEnvironment('PREMIUM_GATES', defaultValue: false);

/// Accounts on the real Firebase project instead of the device's own store.
///
/// ON by default, and that is a decision made the hard way: with it off, the
/// only record that could match a password lived in the app's own data, so an
/// install that wiped that data locked a paying member out of an account that
/// still existed on the server. A build flag that has to be remembered is the
/// same trap as a version constant nobody bumps, so the server is the default
/// and a build must ask, in so many words, for the device store instead:
/// `--dart-define=FIREBASE_ACCOUNTS=false`. The tests that exercise the local
/// store pass their own service and never touch this flag.
const bool firebaseAccounts =
    bool.fromEnvironment('FIREBASE_ACCOUNTS', defaultValue: true);

/// The one-time code that makes an account the owner of a device.
///
/// Empty by default, which means an ordinary build has no way to become the
/// owner at all: not by typing an address, not by anything on the phone. A
/// build that needs an owner is given the code at build time with
/// `--dart-define=OWNER_BOOTSTRAP=...`, and whoever holds the build config
/// enters it once on the account screen. The code is in the APK, so it keeps
/// out a stranger with the app, not a determined reverse engineer; the real
/// answer is a server-side role, which is what the Firebase path moves to.
const String ownerBootstrapCode =
    String.fromEnvironment('OWNER_BOOTSTRAP', defaultValue: '');

/// Whether the build carries the debug tools.
///
/// Off in every build that ships. The one tool behind it is the last InBody
/// read as the recogniser saw it, which is raw text off a member's sheet: it is
/// there so a wrong reading can be screenshotted and fixed, and it is not
/// something a member's build should be able to open. On only when a build asks
/// for it: `--dart-define=DEBUG_TOOLS=true`.
const bool debugTools =
    bool.fromEnvironment('DEBUG_TOOLS', defaultValue: false);
