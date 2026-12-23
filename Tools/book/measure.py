#!/usr/bin/env python3
"""Measures the 110 colors of the 1821 edition from two public-domain scans, into colors-1821.csv.

Usage: measure.py GETTY_JP2_FOLDER SMITHSONIAN_JP2_FOLDER      (needs NumPy, and Pillow with JPEG 2000)

The folders are the unzipped "Single Page Processed JP2" files of the Internet Archive items
gri_c00033125012743312 (Getty Research Institute) and wernersnomencla00wern (Smithsonian Libraries).

1. Each swatch is the median of its middle. The Getty copy is scaled so that the paper around the swatches is a
   warm white, and the scan's stray light is taken off.
2. One linear fit over all 110 colors removes the general difference between the two scanners.
3. What still differs is age. Pigments fade and don't revive, so each color is a mean of the copies that leans
   toward the livelier one.
"""
import csv
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# leaf: (first number, last number, middle of the first swatch, middle of the last), as fractions of the page.
GETTY = {
    29: (1, 8, (0.4801, 0.2241), (0.4722, 0.6468)),
    33: (9, 16, (0.4801, 0.2305), (0.4696, 0.65)),
    37: (17, 23, (0.5025, 0.2261), (0.4972, 0.5847)),
    41: (24, 34, (0.4873, 0.2058), (0.465, 0.7189)),
    45: (35, 45, (0.4887, 0.2143), (0.4729, 0.729)),
    49: (46, 53, (0.5005, 0.2318), (0.4887, 0.6492)),
    52: (54, 61, (0.2494, 0.249), (0.2479, 0.674)),
    56: (62, 68, (0.2286, 0.2235), (0.2258, 0.5891)),
    59: (69, 75, (0.503, 0.2318), (0.4944, 0.582)),
    63: (76, 81, (0.4744, 0.2252), (0.4679, 0.516)),
    66: (82, 90, (0.2444, 0.2375), (0.2358, 0.7109)),
    69: (91, 99, (0.4965, 0.2468), (0.4887, 0.7219)),
    73: (100, 110, (0.5037, 0.2107), (0.4918, 0.8145)),
}
SMITHSONIAN = {
    40: (1, 8, (0.349, 0.2199), (0.3455, 0.738)),
    44: (9, 16, (0.347, 0.1925), (0.3348, 0.7042)),
    48: (17, 23, (0.3475, 0.1925), (0.3422, 0.6295)),
    56: (24, 34, (0.3464, 0.184), (0.3393, 0.8102)),
    60: (35, 45, (0.3786, 0.1819), (0.3786, 0.8098)),
    64: (46, 53, (0.362, 0.2073), (0.362, 0.718)),
    66: (54, 61, (0.365, 0.2067), (0.3635, 0.727)),
    79: (69, 75, (0.3192, 0.2015), (0.3227, 0.6299)),
    85: (62, 68, (0.2849, 0.1998), (0.2797, 0.6453)),
    90: (76, 81, (0.353, 0.2098), (0.353, 0.566)),
    93: (82, 90, (0.2982, 0.2116), (0.2982, 0.7926)),
    95: (91, 99, (0.2785, 0.216), (0.2755, 0.7977)),
    100: (100, 110, (0.3642, 0.1747), (0.3602, 0.9077)),
}
PAPER = np.array([248, 243, 230]) / 255
STRAY_LIGHT = 0.012

LMS = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                [0.2119034982, 0.6806995451, 0.1073969566],
                [0.0883024619, 0.2817188376, 0.6299787005]])
LAB = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                [1.9779984951, -2.4285922050, 0.4505937099],
                [0.0259040371, 0.7827717662, -0.8086757660]])


def linear(v):
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def encoded(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, 12.92 * v, 1.055 * v ** (1 / 2.4) - 0.055)


def to_lab(rgb):
    return np.cbrt(rgb @ LMS.T) @ LAB.T


def from_lab(lab):
    return ((lab @ np.linalg.inv(LAB).T) ** 3) @ np.linalg.inv(LMS).T


def middle(image, x, y, half):
    box = image.crop((int(x - half), int(y - half), int(x + half), int(y + half)))
    return np.median(np.asarray(box).reshape(-1, 3), axis=0) / 255


def swatches(folder, leaves):
    for leaf, (first, last, start, end) in leaves.items():
        path = next(Path(folder).glob(f"*_{leaf:04d}.jp2"))
        image = Image.open(path).convert("RGB")
        w, h = image.size
        step = [(end[k] - start[k]) / (last - first) for k in (0, 1)]
        places = {n: ((start[0] + (n - first) * step[0]) * w, (start[1] + (n - first) * step[1]) * h)
                  for n in range(first, last + 1)}
        yield image, places


def getty(folder):
    colors = np.zeros((110, 3))
    for image, places in swatches(folder, GETTY):
        spots = list(places.values())
        between = [middle(image, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 14) for a, b in zip(spots, spots[1:])]
        scale = linear(PAPER) / linear(np.median(between, axis=0))
        for n, (x, y) in places.items():
            colors[n - 1] = linear(middle(image, x, y, 45)) * scale
    return np.clip((colors - STRAY_LIGHT) / (1 - STRAY_LIGHT), 0.0005, None)


def smithsonian(folder):
    colors = np.zeros((110, 3))
    for image, places in swatches(folder, SMITHSONIAN):
        for n, (x, y) in places.items():
            colors[n - 1] = linear(middle(image, x, y, image.size[0] * 0.016))
    return colors


def matched(other, reference):
    """`other` after the linear change that best brings all its colors to `reference`, outliers counting less."""
    columns = np.c_[other, np.ones(len(other))]
    trust = np.ones(len(other))
    for _ in range(20):
        weight = (trust / np.maximum(reference.max(axis=1), 0.05))[:, None]
        fit = np.linalg.lstsq(columns * weight, reference * weight, rcond=None)[0]
        result = np.clip(columns @ fit, 0.0005, None)
        trust = 1 / np.maximum(np.linalg.norm(to_lab(result) - to_lab(reference), axis=1), 0.02)
    return result


def main():
    first = getty(sys.argv[1])
    first_lab = to_lab(first)
    second_lab = to_lab(matched(smithsonian(sys.argv[2]), first))
    gap = np.linalg.norm(first_lab - second_lab, axis=1)
    print(f"difference between the copies: median {np.median(gap):.3f}, largest {gap.max():.3f}")
    bold = [np.hypot(lab[:, 1], lab[:, 2]) ** 2 + 0.0004 for lab in (first_lab, second_lab)]
    share = (bold[0] / (bold[0] + bold[1]))[:, None]
    result = np.rint(encoded(from_lab(first_lab * share + second_lab * (1 - share))) * 255).astype(int)
    with open(Path(__file__).with_name("colors-1821.csv"), "w", newline="") as out:
        table = csv.writer(out, lineterminator="\n")
        table.writerow(["number", "srgb", "copies differ by"])
        for n in range(110):
            table.writerow([n + 1, "#%02x%02x%02x" % tuple(result[n]), f"{gap[n]:.3f}"])


if __name__ == "__main__":
    main()
