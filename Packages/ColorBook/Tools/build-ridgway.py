#!/usr/bin/env python3
"""Builds Sources/ColorBook/Resources/ridgway-1912.json from ridgway-scan.csv.

ridgway-scan.csv holds one row for each color in Robert Ridgway's "Color Standards and Color
Nomenclature" (Washington, 1912): its name, plate, hue number, dullness (the prime marks), tone letter,
and the median sRGB value of its paint chip in a scan of the printed plates. The book is in the public
domain in the United States.

Run it from the package folder: python3 Tools/build-ridgway.py
With --check it writes nothing and fails if the committed book is out of date.
"""
import csv
import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources/ColorBook/Resources/ridgway-1912.json"

# What each name is named after. A name whose root is not here has no kind, so it is in the book but is
# not offered as something a player could picture.
KINDS = {
    "plant": """Absinthe, Acajou, Aconite, Ageratum, Amaranth, Artemisia, Asphodel, Aster, Auricula,
        Begonia, Bittersweet, Buckthorn, Calla, Campanula, Capucine, Cedar, Celandine, Chestnut, Chicory,
        Commelina, Cornflower, Corydalis, Dahlia, Daphne, Elm, Eugenia, Eupatorium, Flax-flower, Forest,
        Forget-me-not, Gentian, Geranium, Gnaphalium, Grass, Hellebore, Hyacinth,
        Hydrangea, Hyssop, Ivy, Laelia, Leaf, Lichen, Lily, Lobelia, Mahogany, Mallow, Marguerite, Meadow,
        Mignonette, Myrtle, Nopal, Pansy, Perilla, Petunia, Phlox, Pleroma, Reed, Safrano, Salvia,
        Shamrock, Sorghum, Squill, Straw, Tilleul, Verbena, Vernonia, Vetiver, Walnut, Wistaria, Yew,
        Primrose, Avellaneous, Hazel""",
    "animal": """Calliste, Castor, Chaetura, Chamois, Coral, Cotinga, Duck, Fawn, Gull, Hathi,
        Jay, Motmot, Mouse, Parrot, Parula, Peacock, Ramier, Rainette, Seal, Seashell, Shell, Sepia,
        Shrimp, Turtle, Warbler, Taupe, Salmon, Pearl, Ox-blood, Liver, Bone, Ivory""",
    "mineral": """Amber, Amethyst, Antimony, Azurite, Barium, Baryta, Beryl, Cadmium, Calamine, Carnelian,
        Chalcedony, Chessylite, Chromium, Chrysolite, Chrysoprase, Clay, Cobalt, Emerald,
        Fluorite, Garnet, Haematite, Iron, Jade, Jasper, Malachite, Manganese, Massicot, Microcline,
        Nickel, Olivine, Opaline, Plumbago, Pyrite, Rhodonite, Serpentine, Slate, Smalt, Spinel, Stone,
        Strontian, Sulphur, Terra Cotta, Thulite, Tourmaline, Turquoise, Tyrolite, Ultramarine, Variscite,
        Verdigris, Zinc, Lime, Brick, Glass""",
    "chemist": """Acetin, Alizarine, Aniline, Anthracene, Benzo, Benzol, Diamin-Azo, Diamine, Eosine,
        Ethyl, Haematoxylin, Indulin, Methyl, Naphthalene, Nigrosin, Phenyl, Primuline, Rhodamine,
        Rocellin, Rosolane, Sulphate, Sulphine, Cyanine, Magenta, Xanthine, Oxide, Martius,
        Madder""",
    "place": """American, Andover, Antwerp, Argyle, Berlin, Biscay, Bordeaux, Brazil, Bremen, Brussels,
        Capri, Chatenay, China, Chinese, Columbia, Congo, Corinthian, Danube, Delft, Dresden, Dutch,
        English, Eton, Etruscan, French, Guinea, Helvetia, Hessian, Indian, Italian, Japan, Javel, Kildare,
        Killarney, Lincoln, Lyons, Montpellier, Morocco, Naples, Natal, Neuvider, Neva, Niagara, Nile,
        Olympic, Ontario, Orient, Oriental, Oural, Paris, Persian, Pompeian, Prussian, Roman, Roslyn,
        Russian, Sorrento, Sudan, Tiber, Tyrian, Venetian, Venice, Verona, Windsor, Yale""",
    "person": """Ackermann's, Alice, Argus, Army, Bishop's, Blanc's, Bradley's, Cadet, Chapman's, Colonial,
        Cossack, Court, Dauphin's, Diva, Empire, Gendarme, Gobelin, Hay's, Hortense, Isabella, Kaiser,
        King's, Kronberg's, Leitch's, Mathews', Mazarine, Medici, Mikado, Navy, Payne's, Pinard, Prout's,
        Puritan, Quaker, Rejane, Rinnemann's, Rood's, Royal, Saccardo's, Sailor, Sanford's, Scheele's,
        Schoenfeld's, Skobeloff, Urania, Vanderpoel's, Vandyke, Varley's, Veronese, Victoria,
        Wedgewood, Yvette""",
    "food": """Apple, Apricot, Cacao, Carob, Carrot, Chartreuse, Chocolate, Cinnamon, Citrine, Citron,
        Claret, Clove, Courge, Cream, Cress, Endive, Grape, Grenadine, Honey, Lemon, Lettuce, Maize,
        Mulberry, Mustard, Oil, Onion-skin, Pea, Peach, Pecan, Pistachio, Plum, Pois, Pomegranate, Prune,
        Raisin, Sage, Spinach, Strawberry, Tea""",
    "thing": """Antique, Bottle, Cameo, Cartridge, Dawn, Dragon's-blood, Flame Scarlet,
        Invisible, Marine, Medal Bronze, Mummy, Night, Old Gold, Picnic, Porcelain, Sayal, Sea, Seafoam,
        Sky, Smoke, Snuff, Storm, Wall, Water, Wax, Winter, Wood""",
}
KIND = {root.strip(): kind for kind, roots in KINDS.items() for root in " ".join(roots.split()).split(",")}

MODIFIERS = set("""light dark deep pale pallid dusky dull medium grayish bluish greenish yellowish reddish
    brownish purplish blackish violaceous vinaceous pinkish clear bright vivid warm""".split())
FAMILY = {
    "Green": "green", "Blue": "blue", "Red": "red", "Yellow": "yellow", "Orange": "orange",
    "Brown": "brown", "Gray": "gray", "Purple": "purple", "Violet": "violet", "Pink": "pink",
    "Buff": "buff", "Black": "black", "White": "white", "Drab": "drab", "Lilac": "purple",
    "Lavender": "violet", "Rose": "pink", "Olive": "olive", "Slate": "gray", "Tawny": "brown",
    "Cinnamon": "brown", "Glaucous": "gray", "Lake": "red", "Umber": "brown", "Ocher": "buff",
    "Carmine": "red", "Citrine": "olive", "Color": None,
}
# This chip is missing from the copy that was scanned, so its color is the midpoint of the chips printed
# above and below it.
MISSING = {"Light Corinthian Red": ("Corinthian Pink", "Corinthian Red")}


def linear(byte):
    value = byte / 255
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def oklab(hex_value):
    r, g, b = (linear(int(hex_value[i : i + 2], 16)) for i in (0, 2, 4))
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    )


def point(hex_value):
    """Lightness, a, b, and chroma in ten-thousandths, and hue in hundredths of a degree."""
    lab = [round(value * 10000) for value in oklab(hex_value)]
    chroma = round(math.hypot(lab[1], lab[2]))
    hue = round(math.degrees(math.atan2(lab[2], lab[1])) * 100) % 36000 if chroma else 0
    return [*lab, chroma, hue]


def midpoint(first, second):
    return "".join(
        "%02x" % ((int(first[i : i + 2], 16) + int(second[i : i + 2], 16) + 1) // 2) for i in (0, 2, 4)
    )


def split(name):
    """The name without its color word, the color word, and the color family."""
    words = re.sub(r" \(\d\)$", "", name).split()
    last = words[-1]
    if last not in FAMILY and "-" in last and last.split("-")[-1] in FAMILY:
        last = last.split("-")[-1]
    if len(words) > 1 and last in FAMILY:
        return " ".join(words[:-1]), words[-1], FAMILY[last]
    return " ".join(words), None, FAMILY.get(last)


def build():
    rows = list(csv.DictReader(open(ROOT / "Tools/ridgway-scan.csv", encoding="utf-8")))
    scans = {row["name"]: row["scan_srgb"] for row in rows}
    entries, seen, used = [], {}, set()
    for row in rows:
        name = row["name"]
        color = midpoint(*(scans[n] for n in MISSING[name])) if name in MISSING else row["scan_srgb"]
        root, word, family = split(name)
        kind = None if root.split()[0].lower() in MODIFIERS else KIND.get(root)
        if kind:
            used.add(root)
        slug = re.sub(r"[^a-z0-9]+", "-", name.lower().replace("'", "").replace("é", "e")).strip("-")
        seen[slug] = seen.get(slug, 0) + 1
        if seen[slug] > 1:
            slug += f"-{seen[slug]}"
        entry = {"id": slug, "name": name, "root": root}
        if word:
            entry["colorWord"] = word
        if family:
            entry["family"] = family
        if kind:
            entry["kind"] = kind
        entry["srgb"] = "#" + color
        entry["point"] = point(color)
        if name in MISSING:
            entry["note"] = "Chip missing from the scanned copy; color taken from its two neighbors."
        entries.append(entry)
    unused = sorted(set(KIND) - used)
    if unused:
        sys.exit("roots tagged but not in the book: " + ", ".join(unused))
    head = {
        "format": 1,
        "id": "ridgway-1912",
        "title": "Color Standards and Color Nomenclature",
        "author": "Robert Ridgway",
        "year": 1912,
        "source": "Colors measured from a scan of the printed plates",
        "terms": {"status": "publicDomain", "notice": "Published in Washington, D.C., in 1912; in the "
                  "public domain in the United States."},
    }
    lines = [json.dumps(entry, ensure_ascii=False, separators=(",", ":")) for entry in entries]
    text = json.dumps(head, ensure_ascii=False, indent=1)[:-2] + ',\n "entries": [\n' + ",\n".join(lines) + "\n]}\n"
    json.loads(text)
    return text, entries


text, entries = build()
if "--check" in sys.argv:
    if OUT.read_text(encoding="utf-8") != text:
        sys.exit("ridgway-1912.json is out of date: run python3 Tools/build-ridgway.py")
    print("ridgway-1912.json is up to date")
else:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8")
    pictured = [entry for entry in entries if "kind" in entry]
    print(len(entries), "colors,", len(pictured), "with a kind,", len({e["root"] for e in pictured}), "roots")
