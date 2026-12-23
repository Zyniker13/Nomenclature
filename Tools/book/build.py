#!/usr/bin/env python3
"""Builds the game's name book, werner-1821.json, from werner-1821.tsv (words) and colors-1821.csv (colors).

With --check it writes nothing and fails if the committed book is out of date.
"""
import csv
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "Packages/Voyage/Sources/Voyage/Resources/werner-1821.json"
# The tags in the TSV that ColorBook files under another heading. "color" means the name is only color words.
KINDS = {"material": "thing", "weather": "thing", "color": None}


def point(srgb):
    """The color in OKLab, in whole ten-thousandths, computed as ColorBook does."""
    r, g, b = (v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
               for v in (int(srgb[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    lms = [(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3),
           (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3),
           (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)]
    rows = [(0.2104542553, 0.7936177850, -0.0040720468), (1.9779984951, -2.4285922050, 0.4505937099),
            (0.0259040371, 0.7827717662, -0.8086757660)]
    light, a, b = (round(10_000 * sum(k * v for k, v in zip(row, lms))) for row in rows)
    chroma = round(math.hypot(a, b))
    hue = round(math.degrees(math.atan2(b, a)) * 100) % 36_000 if chroma else 0
    return [light, a, b, chroma, hue]


def entries():
    with open(HERE / "colors-1821.csv", newline="") as table:
        colors = {int(row["number"]): row["srgb"] for row in csv.DictReader(table)}
    for line in (HERE / "werner-1821.tsv").read_text().splitlines():
        if line.startswith("#"):
            continue
        number, name, kind, animal, vegetable, mineral, note = line.split("|")
        root, word = name.rsplit(" ", 1)
        entry = {"id": re.sub("[^a-z]+", "-", name.lower().replace("'", "")), "name": name, "root": root,
                 "colorWord": word, "family": {"Grey": "gray"}.get(word, word.lower())}
        kind = KINDS.get(kind, kind)
        if kind:
            entry["kind"] = kind
        srgb = colors[int(number)]
        examples = {"animal": animal, "vegetable": vegetable, "mineral": mineral}
        entry |= {"srgb": srgb, "point": point(srgb), "number": int(number),
                  "examples": {k: v for k, v in examples.items() if v}, "note": note}
        yield json.dumps(entry, ensure_ascii=False)


def main():
    head = {
        "format": 1, "id": "werner-1821", "title": "Werner's Nomenclature of Colours", "author": "Patrick Syme",
        "year": 1821,
        "source": "The second edition (Edinburgh, 1821), read and measured from the copies scanned by the Getty "
                  "Research Institute and Smithsonian Libraries. Spelling is modernized.",
        "terms": {"status": "publicDomain", "notice": "Colors and examples from Patrick Syme, Werner's Nomenclature "
                                                      "of Colours, second edition, Edinburgh, 1821. Public domain."},
    }
    text = json.dumps(head, ensure_ascii=False, indent=1)[:-2] + ',\n "entries": [\n  '
    text += ",\n  ".join(entries()) + "\n ]\n}\n"
    json.loads(text)
    if "--check" in sys.argv:
        if OUT.read_text() != text:
            sys.exit("werner-1821.json is out of date: run Tools/book/build.py")
        print("werner-1821.json is up to date")
    else:
        OUT.write_text(text)


if __name__ == "__main__":
    main()
