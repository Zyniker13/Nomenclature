# ColorBook

Named colors, color math, and a seeded random generator, shared by five games about naming colors. It is a Swift package that uses only Foundation, and it builds on Linux, iOS 17, and macOS 14.

## Using It

Copy this folder, unchanged, to `Packages/ColorBook` in the game's repository. Run `sh Packages/ColorBook/Tools/checksums.sh` in CI: it fails if any file differs from the shared copy. Changes are made once, in the shared copy, with a new `VERSION`; the games then copy it again.

```swift
import ColorBook

let book = NameBook.ridgway1912
let choices = book.picturable              // the 455 names a player can reason about
let prussian = book.entry(id: "prussian-blue")!
prussian.root                              // "Prussian"
prussian.kind                              // .place
prussian.srgb.hex                          // "#335185"
prussian.point.spokenDescription           // "dark, soft blue"
let other = try NameBook(json: data)       // any book in this format; throws if it has a problem
```

**What stays fixed.** Games rebuild daily puzzles and shared codes from a seed, so within version 1 the entries of a built-in book, their order, `picturable`, every `point`, and the random sequence never change. A change to any of them is version 2.

## The Integer Scale

`ColorPoint` holds OKLab in whole numbers, so rules reach the same result on every device.

| Value | Scale |
| --- | --- |
| `lightness`, `a`, `b`, `chroma`, and every distance | Ten-thousandths: 10,000 is 1.0 |
| `hue` | Hundredths of a degree: 0 to 35,999 |

Every comparison returns a signed difference, so a game applies its own margin: `lightnessDifference(from:)`, `chromaDifference(from:)`, `hueDifference(from:)` (the shortest way round, at most 18,000), `distance(to:)`, and `nearness(to:over:)`. `isNearGray` marks colors whose hue is not a fair clue. `hueWord` gives one of seven hue words for an angle.

## Random Numbers

`SeededRNG(seed:)` gives the same sequence everywhere. Its state is Codable. `SeededRNG.dealSeed(sessionSeed:index:)` makes a seed for each round.

## The Book Format

One JSON object: `format` (1), `id`, `title`, `author`, `year`, `source`, `terms`, and `entries`. Each entry has `id`, `name`, `root` (the name without its color word), `srgb`, and `point` (`[lightness, a, b, chroma, hue]`), and may have `colorWord`, `family`, `kind`, `number`, `examples` (`animal`, `vegetable`, `mineral`), and `note`. `NameBook.problems()` lists everything wrong with a book.

`terms.status` is `publicDomain`, `open`, or `licensed`. Show names through `displayName(of:)` and `displayRoot(of:)`, which add `terms.namePrefix` when a licensed owner's mark must come before each name. A game must refuse a `licensed` book unless it holds the permission.

## The Ridgway Book

`ridgway-1912.json` holds all 1,117 rows of Robert Ridgway's *Color Standards and Color Nomenclature* (Washington, 1912), which is in the public domain in the United States.

- **Colors.** Each is the median color of its paint chip in a scan of the printed plates (`Tools/ridgway-scan.csv`). They show one copy after more than a century, so some have aged. Black, for example, reads as a dark green-gray.
- **One missing chip.** Light Corinthian Red has fallen out of the scanned copy. Its color is the midpoint of the two chips beside it, and its entry says so.
- **Kinds.** What each name is named after was tagged by hand for these games. Some names are left without a kind because they are only color words, are too obscure to reason about, or describe skin.
- **Repeated roots.** Some roots appear twice, as in Prussian Blue and Prussian Red. A game that shows roots should not deal two entries with the same root.

Run `python3 Tools/build-ridgway.py` to rebuild it, or add `--check` to confirm that it is up to date.
