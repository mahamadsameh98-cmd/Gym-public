# Testing the sell path by hand

What a person needs to walk 2.0.96 through the one path that sells: a gym owner
signs up, a member finds him, subscribes, checks in with his code, and the gym
sees him.

Everything in this document was proven without a phone: 602 tests, and the rules
proven against the emulator with real accounts. Nothing in it has been done on
hardware. That is what this walk is for.

## What you need

- Two phones. Not one phone with two accounts: the scan needs a camera pointed
  at the other screen.
- Three accounts on the real project (`gymreach-app-eg`):
  - **A gym owner.** A fresh address, not one that already applied. He applies
    from inside the app: account → «قدّم جيمك».
  - **A member.** Another fresh address. This is the account that scans nothing
    and approves everything.
  - **The platform owner.** His own account, the one with the owner record. He
    approves the application and activates the branch.
- Network on both phones, and Google Play Services on the gym's phone (the
  barcode reader downloads its model from there on first use).
- The APK from the build, installed on both phones.

## Before you start

In the Firebase console, for `gymreach-app-eg`:

1. `providers` should hold one document per approved provider.
2. `gyms` should hold the seeded catalogue and, after the approval below, the
   new gym's own document with `seed: false` and `ownerUid` set to the owner's
   uid.
3. `applications` holds the application with `status: pending` until it is
   approved.

If the application is approved but `gyms/{providerId}` does not exist, the
approval is half-done: that gym has a door and no room, and it will show an empty
page with no branch to activate.

## The walk, in order

Each step says what you should see. If you see something else, stop there: the
step after it will not mean anything.

### 1. The gym owner applies

Gym phone, signed in as the gym owner: account → «قدّم جيمك» → choose «جيم», fill
the name, the area, the phone, and use «استخدم موقعي الحالي» for the pin.

**You should see:** the application submitted, and the account still an ordinary
member account. Nothing promises access yet, and the dashboard is not there.

**Do not use a typed location.** The pin comes from the device; a typed
coordinate is refused by design.

### 2. The platform owner approves

His own phone, as the platform owner: admin home → «طلبات المقدمين» → the
application → approve.

**You should see:** the application gone from the pending list, and the new
provider in the admin list under «الجيمات».

**In the console:** `providers/p-<applicationId>`, `providerInvites/<owner uid>`,
`gyms/p-<applicationId>` and `gyms/p-<applicationId>/branches/main` — four
documents, written together. If only the first two exist, the app was built
before 2.0.96.

### 3. The gym owner opens his dashboard

Gym phone, same account: settings → the provider door. It opens because the
invite names his account.

**You should see:** the gym dashboard, with «صفحة الجيم» and «امسح كود العضو» at
the top of the home tab. «صفحة الجيم» opens a form with his name in it; change
the name, save, and the member-facing page shows the new name.

### 4. The gym scans, the member approves

Gym phone: «امسح كود العضو» → «افتح الكاميرا».

Member phone: account → «طلبات الجيمات».

**You should see, on the member's phone:** «أيرون هاوس» (or whatever the gym is
called) with «مسح كودك وعايز يربطك بحسابه» and an «أوافق» button. Tap it.

**Back on the gym's phone:** the screen changes from «مستنيين موافقة العضو» to
«العضو وافق» within about three seconds, without touching it.

**First scan on a fresh phone:** the camera may show nothing for a few seconds
while the barcode model downloads. The screen says «بنجهّز قارئ الأكواد… أول مرة
بياخد شوية على النت». That is expected once. If it stays there, the download is
not finishing — see the break points below.

### 5. The gym writes the plan and the price

Gym phone: «افتح اشتراك للعضو» → pick one of the gym's own plans.

**You should see:** «اتفتح للعضو <الخطة> لحد <المدة>», and the member in
«أعضاء الجيم والدخول» with his name, his plan, his end date and the days left.

No price is typed anywhere: the number is the gym's own plan price.

### 6. The member sees his card

Member phone: the card tab.

**You should see:** the gym's name, the plan, the end date, and «شغال». This is
read from the database by his account, not from the phone's own storage, which is
what makes it survive a reinstall.

### 7. The gym records a visit

Gym phone: «أعضاء الجيم والدخول» → «سجّل دخول النهاردة» next to the member.

**You should see:** the visit in «آخر الدخول» with his name and the date, and on
the member's card, «آخر دخول: <التاريخ>».

### 8. The platform activates the branch

Platform owner's phone: admin → «اشتراكات المقدمين» → «سجلوا من التطبيق» → the
gym → «شغّل» → 90 يوم.

**You should see:** the pill change from «مفعّلش» to «مفعّل لحد <تاريخ>».

**Then on the gym's phone:** if the branch was not activated, the scan screen
says «فرع الجيم مش مفعّل عندنا… فتح الاشتراكات بيحتاج الفرع يكون مفعّل». After the
activation, that line is gone.

## The three places it is most likely to break

1. **The barcode model on first use.** The reader is unbundled: the model comes
   from Google Play Services the first time a gym scans. A phone without Play
   Services, or on a bad connection, gets a camera that never returns a code. The
   screen says it is getting ready and then offers a retry; if that is all you
   ever see, the phone cannot download the model and the scan will not work
   there. Check Play Services and the connection before believing anything else.

2. **The approval writing four documents.** If the application is approved but
   `gyms/p-<id>` or its `branches/main` is missing, the gym has no page and no
   branch, and both step 3 and step 8 will look broken for a reason that has
   nothing to do with them. Check the four documents in the console first.

3. **The member's approval reaching the gym.** The gym's screen polls one
   document every three seconds. If the member's tap does not show on the gym's
   phone, the question is whether the member's write landed: look at
   `providerLinks/<providerId>-<hash>` and see whether it says `confirmed` with
   his uid. If it does and the gym's screen still waits, the gym's phone is
   reading a different document id, which means the code it scanned was not the
   code the member's account holds.

## What a failure should include

So it can be fixed without a second walk:

- which step, and the exact sentence on the screen (a photo is best);
- which account, on which phone;
- the time, to the minute;
- for steps 2, 4 and 8, the document in the console that disagrees.

## What not to conclude

- A spinner is not a failure yet: the app says what it is doing, and the only
  spinners left are the ones with a sentence under them.
- A camera that shows nothing on the first scan is the model downloading until
  the screen says otherwise.
- «مفيش تطابق» should never appear. If it does, that is a fault in this build,
  not a problem with the member's code.
