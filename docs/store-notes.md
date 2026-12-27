# Things to settle before the app goes to a store

Notes that are not build tasks, written down here so they are found before
submission rather than after.

## The camera permission and the Play listing

The provider's scan screen reads a member's QR code, so the app declares the
camera permission. Declaring it does not prompt anyone at install; Android asks
at the moment the scanner opens, which only a provider ever reaches.

What it does do is show «Camera» on the Play listing for every install,
including a gym member's, and a member reading "camera" on a fitness app will
ask why. The answers, in the order I would try them:

1. Say it on the listing, in the app's own words: the camera reads a member's
   code at the door and nothing else, and it is only ever opened from a
   provider's screen.
2. If that is not good enough, split the provider side into its own app or a
   build flavour, so a member's install carries no camera permission at all.
   That is a product decision and a second Play listing.

Do not change the manifest to dodge this: an undeclared camera that the app
opens is a broken scan on every phone.

## Chat encryption

Chat is device-local with ciphertext at rest on the device. Moving it to a
server needs a key both people hold, which is a design decision, not a task.
See docs/migration-plan.md.
