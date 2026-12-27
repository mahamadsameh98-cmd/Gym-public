# Contributing

## A real member's report is never a fixture

GymReach reads InBody sheets. Those sheets carry somebody's weight, body fat,
muscle mass and age, which is health data. It does not belong in this
repository, in a test, in a doc, in a screenshot, in a log or in a zip of the
source.

- Tests that need a sheet use `test/fixtures/inbody-synthetic-sheet.png`, a
  made-up sheet with the same layout and nobody's numbers, and its reader dump
  `test/fixtures/inbody-synthetic-ocr.json`.
- A real capture, and any dump or crop made from one, stays on the machine that
  took it. `test/fixtures/captures/` and `inbody-dumps/` are ignored for that
  reason.
- If you need a new case, change the synthetic sheet, regenerate the dump, and
  commit both. Do not paste a real reading into a test to make it pass.
- Screenshots for review are rendered against the synthetic sheet.

This applies to anything derived from a report as well: expected values in a
test, a doc that quotes a read, an example in a comment.
