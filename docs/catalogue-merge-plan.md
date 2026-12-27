# Making an approved provider appear on a member's phone

## What is broken

`ApplicationsRepository.decide(approve: true)` writes, in one batch:
`applications/<id>` status, `providers/<p-id>`, `providerInvites/<uid>`, and for a
gym `gyms/<p-id>` plus `gyms/<p-id>/branches/main`.

The member's app reads none of it. `GymsScreen`, the home list and the community
screen call `widget.api.gyms()`, which is `MockApiClient.gyms()` — the in-memory
demo catalogue. `CatalogueRepository` reads the Firestore `gyms` collection and
has no call site anywhere in `lib/`.

So an approval is real and invisible. The emulator cannot show this, because
with Firebase absent the admin queue is the demo store too.

## The shape of the fix

One reader, two sources, and a label on the rows that are demo.

1. `MemberCatalogue` (new, `lib/data/catalogue/member_catalogue.dart`):
   - reads `CatalogueRepository.allGyms()` when Firebase is up;
   - reads the demo list from `api.gyms()` always;
   - merges by id: a real gym with the same id replaces its demo row;
   - marks every row that came from the demo list, so the screen can say so.

2. `Gym` gains one field, `origin` (`real` or `demo`), defaulted to `demo` so no
   existing fixture silently claims to be real. Nothing else about the model
   changes: distance, rating and prices stay whatever the row carries, and a real
   row with no coordinates still sorts last and says so, as the distance rule
   already requires.

3. `GymsScreen`, home and community take a `Future<List<Gym>> Function()` that
   defaults to the demo list, so every existing test keeps working and the app
   hands in the merged reader. Tests can hand in a fixed list.

4. The demo rows carry the existing demo note. A real row carries no note.

## The test that has to exist before this is called fixed

A test with a fake `CatalogueRepository` returning one real gym and a demo list
returning two: the screen shows three, the real one is not labelled demo, the two
demo ones are, and a real gym whose id matches a demo gym appears once, with the
real row's name.

That test is a layout test of the merge, not proof of the chain. The chain is
proved only on a phone: approve an application, open the member's list on another
account, see the gym. Until that has happened this is not fixed, and the report
says so in those words.

## Same for coaches and nutritionists

`coaches` and the nutritionist provider list are read the same way and get the
same merge. One reader, three collections, one label rule.
