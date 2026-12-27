# Design

## The Rules

1. **Two seats.** The Collector sees three specimens' true colors. The Curator has a page of the book (names and examples) and a box of paints. The page and the box hold the same colors, and nothing says which goes with which.
2. **The card.** Both know the colors on the card. It starts with eight, far apart.
3. **Letters.** For each specimen the Collector writes up to three comparisons with colors on the card: lighter, darker, bolder, or duller than one, or nearer one than another. A comparison must be true by a margin that an eye can see. The game refuses one that is false or too close.
4. **Questions.** For each specimen the Curator may spend a stamp to ask, "Is it like this?" of one example in the book. The Collector answers the same, close, or far off, by eye. A voyage has ten stamps.
5. **Plates.** The Curator gives each specimen a paint and a name. A plate earns a point for the paint, a point for the name, and one more for both.
6. **The unveiling.** The true colors join the card, whatever was printed.
7. **Home.** After five landfalls, with boxes of 8, 9, 10, 11, and 12 paints, each stamp left is worth a point. The best score is 55.

The daily packet is one landfall with a box of 12, a card of 14, and two stamps. Its colors come from the date.

## Why

- **Knowledge is split, not hidden.** Neither player can finish alone: one has the color, and the other has the names. Names are matched to paints by reasoning about a mallard or a ripe pear.
- **A mistake is not a dead end.** The true color always joins the card, so a poor start still gives the next letter more words.
- **No typed text.** Letters are built from set phrases, so nothing needs policing.
- **The ground is gray.** Every color on the screen that isn't a specimen, a paint, or the card is a plain gray, so that nothing tints the eye. Paints sit on the same light mat in light and dark appearance.
- **It can be played without color vision.** Paints can be described in words, and paints that a letter rules out can be marked. VoiceOver always speaks the description.

## The Numbers

Colors are compared in OKLab, in whole ten-thousandths, so every device agrees.

| Rule | Value |
| --- | --- |
| Least margin for a comparison | 300 |
| Least distance between two colors that meet in a box or on the card | 420 |
| "The same" reaches to | 400 |
| "Close" reaches to | 1,300 |

Two bots playing 200 voyages score 22 (apprentice), 30 (able), and 34 (seasoned) of 55 on average: `swift run -c release --package-path Packages/Voyage voyage-sim 200`.

## Partners Far Away

Two players on two devices sail by Game Center's turn-based matches. Whoever begins is the Collector.

- **A parcel holds the seed and every move**, and nothing else. The app that opens it plays the moves again by the rules, so a parcel can't hold anything the rules don't allow. One from a newer version is set aside until the app is updated.
- **A move is kept first and sent after.** With no connection it waits on the device, and goes when Game Center answers.
- **A partner who goes ahead never hides the true colors.** The voyage stops at each unveiling until the player leaves it.
- **There is no time limit.** Either player may give a voyage up, and the other is told.
- **The only words that aren't the game's own are Game Center names**, which Game Center checks.

## Lessons

A new player starts with a real voyage of two short landfalls on set colors, one in each seat. It can't be lost. It is required once, and opens only after Apple's age check has finished.

## The Age Check

Some places have laws that make every app ask Apple, at launch, whether an age check applies. The game asks. In the United States it also asks for the age range where Apple knows of no such law, because Apple can't yet say so for every state and every Mac. The game changes nothing with the answer: it has no servers, accounts, or age-limited content. It never sees, stores, or sends an age.
