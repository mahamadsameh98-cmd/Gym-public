# The InBody read: the text was missing, not the parser

## What was measured

A photographed InBody270 sheet, the 720x1280 copy that reached us, through
tesseract:

- plain, 3x upscale, autocontrast: **138 words** in the fixture.
- crop to the paper, deskew search, 4x upscale, autocontrast, unsharp,
  psm 4: **503 words** raw, **360 words** in the fixture.

So the parent's finding holds: two thirds of the text was missing from our
read of the picture, and the loss was in the preprocessing, not in the parser.

## What did not follow

With 360 words the geometric reader still placed **0 of 19** values, and it
placed one of them **wrongly**: a value that belongs to a control figure at
the side of the sheet came back as the member's own. A wrong number in a
profile is worse than an empty box, so the parser changes that produced it
are reverted, not shipped.

The text that arrived was still damaged: numbers arrived glued to colons and
slashes, units were mangled, and a few labels lost letters. Cleaning numeric
tokens of that punctuation was tried and did put numbers back in play, but it
also turned unit tokens into numbers and let a control figure through as a
measured one.

The measurements above were taken on a real report. That report is not in this
repository and never will be: the fixtures are a synthetic sheet with the same
layout and none of anybody's data (`test/fixtures/inbody-synthetic-sheet.png`).

## What this means for the next step

1. The document step belongs in the app, before the reader: find the sheet,
   crop to it, correct the angle, scale up, normalise contrast. It needs an
   image library in the app (the `image` package), which the project does not
   have yet.
2. Every change is judged on his sheet, reporting the **word count and the
   value count together**, because either half can be the one failing.
3. The copy we have is 720 pixels wide; his phone captures 2400. Absolute
   counts here understate what the phone can do, which is why the dump from a
   real capture matters more than any further tuning against this file.
