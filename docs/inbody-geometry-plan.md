# The InBody read: geometry instead of the camera's lines

Status: designed, started, not landed. The first attempt is reverted; the
parser on the branch is still the line-based one from 2.1.3.

## Why

On the owner's InBody270 photo the camera does not return the sheet's rows.
It splits a row in two, merges a label with the next column's reference band,
and puts a value one line away from its label. Any parser that requires
"label and value on one line" therefore reads nothing on a real photo, which
is exactly what his phone does.

## The design

- One flat list of words with their boxes. The camera's line grouping stops
  being load-bearing.
- For each field: every place its label appears, then the nearest number to
  the right whose vertical centre is within a third of the label's own height.
  That band is the printed row, wherever the camera put the line break.
- The printed reference band on the row still decides a split decimal
  («75» «5»), and still leaves the field empty when it cannot decide.
- A range is never a value: a number beside a tilde and another number is a
  reference, not a reading.

## The guard that matters most

The foot of the sheet is a history table: the same field names, the same
units, one column per past test. A number read from there is a stale weight
written into his profile, looking exactly like a fresh one. So everything at
or below the token «History» is out of bounds for every field, and a field
whose only candidate is there stays empty.

## What the first attempt broke

Ten existing parser tests: the range refusal, the "several numbers after the
value" confidence rule, the split-decimal tiebreaker, and the qualifier check
after a label ("Target Weight" is not "Weight"). All four have to move into
the geometric version before it can replace the line-based one.

## Still owed

- The pixel size of the captured photo, recorded at capture.
- A dump of the OCR words and boxes from the last capture, behind the admin
  screen, so the phone's real grouping can be measured instead of guessed.
