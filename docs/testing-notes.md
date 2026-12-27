# Testing notes

Rules the harness has to follow, learned the hard way.

## The owner token bypasses the rules

The emulator harness sends `Authorization: Bearer owner` to write documents
without the rules getting in the way. That is useful for setting a scene and
useless for proving anything about the rules: a write made with it succeeds
whether the rule allows it or refuses it.

So: a check that means «the rules allow this» must be made with a real
signed-in account, minted through the auth emulator, and never with the owner
token. A refusal check made with a real account is a real refusal; an allow
check made with the owner token proves only that the emulator can write.

Two checks in the catalogue suite passed for exactly this reason before anyone
noticed, and a green suite that proves nothing is worse than a red one.

## What a fixture is, and saying so

The preview harness seeds reviews, ratings, prices and a member so screens can
be looked at without a phone. Every render that carries seeded values says so
on its face, in the message that carries it, naming which values are fixtures.
Comparing a fixture with the owner's phone is how a phantom bug was chased for
an hour.

## The bar for «done»

Written, analysed, and seen on screen. A screen that compiles is not a screen
that works, and a rule that passes with the owner token is not a rule.

## The type floor

No text in this app is set below 12. Arabic captions and explanatory sentences
are 13, pills and overline labels are 12, and the smallest thing on any screen is
12. This is not a taste rule, it is a correctness rule: at 10.5 and 11 pixels the
hamza under the alif and the tanween over the final letter stop being pixels on a
360-wide phone, so correct Arabic reads as wrong Arabic. We spent three exchanges
on strings that were right in the source and unreadable on the screen, and the
first conclusion each time was that the copy was broken. The type was.

Two habits follow from it. Before treating a wording problem in a render as a
wording problem, look at the same words at 2x: if they read correctly there, the
fault is the size, not the sentence. And when adding a caption, use the shared
`AppText.caption` at 13 rather than a hand-set size, so the floor is not
renegotiated one screen at a time.

## A mock agreeing with a mock proves nothing

The emulator harness runs with Firebase absent, so `forApp()` factories hand the
screens the demo stores: the admin's application queue is `DemoApplicationsStore`
and the member's catalogue is `MockApiClient.gyms()`. A test that approves a
pending application and then looks for the provider in the member's list passes,
and it means nothing: the approval wrote to the demo list and the list read the
demo list. Two mocks agreeing with each other is not evidence of a chain.

This is the same shape as the owner token: a check that proves the rules allow
something has to use a real signed-in account, and a check that proves a write
reaches a reader has to have a real writer and a real reader. On a real phone
the admin queue is Firestore and the member's catalogue is the mock, so the
provider lands in `providers/` and `gyms/` and the member's list has never heard
of it.

The rule that follows: for every chain, name the two ends out loud. If both ends
are the mock, the test is a layout test wearing a chain test's name, and it must
say so in its own comment. The chains that matter — approval to member list,
membership to a second device, scan to membership — need at least one real end
each, or a device.
