# App Store Release

Drafts of what the App Store asks for. Nothing here has been submitted.

## Listing

- **Name:** Nomenclature: Color Game
- **Subtitle:** Name the shade from a letter
- **Category:** Games, with Puzzle and Word as the game subcategories
- **Platforms:** iPhone, iPad, and Mac
- **Keywords:** `werner,paint,clue,guess,two player,deduction,puzzle,daily,words,nature,art,1821,history,co-op`

**Promotional text**

> One of you sees the color. The other has its name. Write a letter that brings them together, with a partner far away, beside you, or one the game provides.

**Description**

> It is 1821. You are abroad with a color in front of you, and no way to send it home. All you can do is write.
>
> Nomenclature is a game for two about describing a color you can't show. The Collector sees each specimen's true color. The Curator has the most famous color book of its age, but its colors are missing, and the paints in the box have no labels.
>
> The Collector writes: darker than the Chestnut, and nearer the Scarlet than the Berlin. The Curator may post one question: is it like the neck of the mallard? Then the Curator prints a plate, with one paint and one name. Right or wrong, the true color joins the card you share, so your next letter has more to say.
>
> - Sail five landfalls, with three colors at each.
> - Play together at one device, or by post through Game Center, with no time limit.
> - Play alone in either seat, with an apprentice, an able, or a seasoned partner.
> - Open the daily packet: three colors, the same for everyone, and one try.
> - Ink the book. Every color you settle fills in your own copy of Werner's Nomenclature of Colours, with its 110 names and their animals, vegetables, and minerals.
> - Play without telling colors apart: every color can be described in words, and paints that a letter rules out can be marked. VoiceOver reads it all.
>
> The names and colors come from the edition that Patrick Syme published in Edinburgh in 1821. No ads, and no data collected.

## Pictures

`StoreTests` takes them from voyages that bots have played. Starting the CI workflow by hand takes them on the largest iPhone and iPad, and on a Mac; they are in the artifacts of that run.

| Order | Picture | What it shows |
| --- | --- | --- |
| 1 | `store-1-curator` | A letter, the paints, and the book with its colors missing |
| 2 | `store-2-collector` | A true color, and a letter being written about it |
| 3 | `store-3-unveiled` | The true colors beside the plates |
| 4 | `store-4-book` | The book, partly inked |
| 5 | `store-5-home` | The ways to play |

## Privacy

**Data not collected.** The game has no servers, accounts, analytics, or advertising. Letters between players go by Game Center, which is Apple's. The game asks Apple's age check at launch. It never sees an age, and keeps only a yes-or-no result and the date, on the device.

## Age Rating

Every question about content is answered "None". There is no web access, no chat, and nothing a player can write to another: letters are built from set phrases, and the only other words shown are Game Center names.

## Before Release

- A voyage between two people with their own Game Center accounts, on real devices
- Apple's age sheet, seen on a real device
- VoiceOver tried by hand on a real device
- A support address, a privacy page, a price, and a copyright line
