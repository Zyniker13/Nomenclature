# Nomenclature

A game for two about describing a color you can't show. It runs on iPhone, iPad, and Mac.

It is 1821. The **Collector** is abroad and sees each specimen's true color. The **Curator** is at home with *Werner's Nomenclature of Colours*, but the book's colors are missing, and the paints in the box have no labels. The Collector writes a letter that compares the specimen with colors they both know. The Curator may ask one question, about one example from the book ("the neck of the mallard"), and then prints a plate: a paint and a name. Right or wrong, the true color joins the card they share, and the next letter has more to work with.

A voyage has five landfalls of three colors. Play it with someone at the same device, or with a partner the game provides. A short daily packet has the same three colors for everyone.

## Where It Stands

| Part | State |
| --- | --- |
| Rules, bots, first lesson, saved games, and the 1821 book | Done and tested on Linux |
| The app | Done; the checks play it on iPhone, iPad, and Mac |
| Play over a distance, through Game Center | Built and tested with a stand-in for Game Center; not yet played between two real accounts |

## Building It

You need Xcode 26.5 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
scripts/test-packages.sh        # the rules, the bots, and the book, on a Mac or on Linux
scripts/lint.sh                 # swift-format and SwiftLint
scripts/test-app.sh iphone      # or ipad, or mac: builds the app and plays it
xcodegen generate               # makes Nomenclature.xcodeproj, to open in Xcode
```

## Finding Your Way

| Folder | What it holds |
| --- | --- |
| `App` | The screens. They draw a `Game` and pass it deeds, and hold no rules. |
| `Packages/Voyage` | `Voyage` (the rules), `Partners` (the bots), and `Desk` (one player's side: drafts, wording, the lesson, and the logbook) |
| `Packages/ColorBook` | Color math and the name-book format, an unchanged copy of a shared package |
| `Tools/book` | The 1821 book as transcribed and measured; [how it was made](docs/THE-BOOK.md) |
| `docs/DESIGN.md` | The rules in full, and why they are so |
| `docs/RELEASE.md` | Drafts for the App Store, and what is left before release |

Nothing a player types ever reaches another player: letters are built from set phrases. The game has no servers and collects nothing.

## Web Pages

This game has no public web page yet. When it gets one, list its address here (one line for each site that has a page). Update every page on the list whenever a release or another change that visitors can see goes public. That includes its release notes.
