# Claude in This Repository

- Read `README.md` and `docs/DESIGN.md` first. Change this repository by pull request, never by a push to `main`.
- This repository is public. Keep names, email addresses, machines, other projects, and how the work is organized out of it, commit messages included.
- Never commit secrets, signing files, or `.env` contents.
- A seed must give the same voyage on every device. `Voyage` and `Partners` use `SeededRNG` and whole numbers only. A change to the deal changes the daily packet, and `golden` in `VoyageTests` guards it.
- `Packages/ColorBook` is an unchanged copy; `Packages/ColorBook/Tools/checksums.sh` checks it.
- Change the book in `Tools/book`, then run `Tools/book/build.py`. Take text and colors only from scans that are in the public domain; [docs/THE-BOOK.md](docs/THE-BOOK.md) names them.
- The lesson's script is in `Packages/Voyage/Sources/Desk/Guide.swift`. What it says about a color must be true; `GuideTests` checks that.
- No text typed by one player ever reaches another. The one exception is the name Game Center shows for a partner.
- Raise `Parcel.version` when a change to the rules or the deal would make an older app misread a far voyage.
- Add a test with every change in behavior. Never skip a test to get green.
- Write lists with the serial comma.
