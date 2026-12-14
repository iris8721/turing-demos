import string
from collections import Counter, defaultdict

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.distance import cdist

from storage import atomic_write

POINTS = 48
SYMBOLS = {
    "#": [[(.28, 1.22), (.09, -.06)], [(.78, 1.22), (.59, -.06)],
          [(-.02, .76), (.95, .81)], [(-.12, .29), (.87, .35)]],
    "+": [[(.39, 1), (.42, .14)], [(.01, .51), (.84, .57)]],
    "*": [[(.33, 1.48), (.34, .82)], [(0, 1.35), (.67, .95)], [(.04, .95), (.64, 1.35)]],
    "/": [[(.7, 1.6), (0, -.23)]],
    "\\": [[(.03, 1.58), (.71, -.18)]],
    "=": [[(-.04, .69), (.72, .73)], [(0, .34), (.78, .36)]],
    "[": [[(.5, 1.6), (.06, 1.58), (.03, -.26), (.54, -.23)]],
    "]": [[(0, 1.57), (.43, 1.56), (.48, -.19), (-.04, -.22)]],
    "_": [[(0, -.13), (1.12, -.1)]],
    "^": [[(0, 1.05), (.38, 1.58), (.76, 1.07)]],
    "|": [[(.09, 1.65), (.13, -.33)]],
    "~": [[(0, .55), (.18, .72), (.43, .66), (.7, .48), (.88, .52), (1.03, .66)]],
    "`": [[(0, 1.56), (.24, 1.2)]],
    "&": [[(.99, .06), (.31, .8), (.23, 1.05), (.26, 1.25), (.4, 1.37), (.59, 1.34),
           (.69, 1.16), (.64, .98), (.37, .78), (.1, .56), (.01, .3), (.11, .08), (.28, .02),
           (.47, .07), (.83, .4), (1, .72)]],
    "{": [[(.51, 1.61), (.34, 1.59), (.27, 1.51), (.3, 1.02), (.26, .83), (.11, .7),
           (.03, .67), (.2, .62), (.3, .51), (.28, .12), (.29, -.11), (.38, -.19), (.53, -.24)]],
}
SYMBOLS["}"] = [[(.56 - x, y) for x, y in SYMBOLS["{"][0]]]


def samples(path):
    letters = defaultdict(list)
    with path.open(encoding="utf-8") as stream:
        for line in stream:
            if line.startswith("WORD "):
                _, char, session = line.split()
                strokes = []
                scale = 100 if "_UJI_" in session else 152
                if char.isascii():
                    letters[char].append(strokes)
            elif "POINTS " in line:
                points = np.fromstring(line.split("#")[1], sep=" ").reshape(-1, 2)
                if len(points):
                    strokes.append(points / scale)
    return letters


def arclength(points):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]


def resample(points, count):
    distance = arclength(points)
    keep = np.r_[True, np.diff(distance) > 0.00001]
    distance = distance[keep]
    at = np.linspace(0, distance[-1], count)
    return np.column_stack([np.interp(at, distance, coord) for coord in points[keep].T])


def normalize(char, strokes):
    sample = np.concatenate(strokes)
    width, height = np.maximum(np.ptp(sample, axis=0), 0.01)
    x0, y0 = sample.min(0)
    top = 1.44 if char.isupper() or char.isdigit() else 1.0
    bottom = -0.58 if char in "gjpqy" else 0
    if char in "bdhkl":
        top = 1.58
    elif char in "it":
        top = 1.32
    elif char == "f":
        top = 1.69
    elif char == "j":
        top = 1.29
    elif char == "Q":
        bottom = -0.1
    elif char in string.punctuation:
        top, bottom = {
            ".": (.06, 0), ",": (.14, -.26), ";": (.85, -.29), ":": (.82, .06),
            "'": (1.48, 1.08), '"': (1.5, 1.12), "-": (.55, .45), "(": (1.51, -.3),
            ")": (1.51, -.3), "<": (1, .1), ">": (1, .1), "$": (1.6, -.19),
        }.get(char, (1.47, 0))
    span = np.clip(height / 5, .03, .10) if char in ".-" else top - bottom
    scale = min((1.95 if char == "@" else 1.7) / width, .8 * span / height + .2 / 5.6)
    if char in '.-":;,\'':
        scale = .174
    if char in "ilI1":
        scale = min(scale, .73 / width)
    paths = []
    for stroke in strokes:
        x, y = stroke.T
        path = np.column_stack(((x - x0) * scale, (height - y + y0) * span / height + bottom))
        if len(path) >= 5:
            path = gaussian_filter1d(path, .70, axis=0, mode="nearest")
        paths.append(path)
    return sorted(paths, key=lambda p: -arclength(p)[-1])


def r_shoulder(paths):
    points = resample(paths[0], POINTS)
    low = points[:, 1].argmin()
    base = points[low]
    stem = points[low:]
    turn = stem[np.argmin(np.abs(stem[:, 1] - .57))]
    return (.9 * abs(turn[0] - base[0]) + .5 * np.linalg.norm(points[-1] - base - [.58, .87])
            + .5 * abs(points[0, 0] - base[0]) + abs(points[-1, 0] - points[-10, 0] - .38))


def fit(char, examples):
    if char in SYMBOLS:
        paths = [[np.array(row) for row in SYMBOLS[char]]]
    else:
        modal = Counter(map(len, examples)).most_common(1)[0][0]
        count = {"f": 2, "z": 1}.get(char, modal)
        paths = [normalize(char, item) for item in examples if len(item) == count]
        if char == "r":
            paths = sorted(paths, key=r_shoulder)[:28]
    lengths = np.median([[arclength(p)[-1] for p in item] for item in paths], axis=0)
    counts = np.floor(lengths / lengths.sum() * (POINTS - 3 * len(lengths))).astype(int) + 3
    counts[0] += POINTS - counts.sum()
    bounds = np.r_[0, counts.cumsum()]
    parts = [slice(a, b) for a, b in zip(bounds[:-1], bounds[1:])]
    points = np.array([np.vstack([resample(p, n) for p, n in zip(item, counts, strict=True)]) for item in paths])
    points[:, :, 0] -= points[:, :, 0].mean(1, keepdims=True)
    flat = points.reshape(len(paths), -1)
    if char in SYMBOLS:
        axes = np.zeros((5, POINTS, 2))
        axes[0] = points[0]
    else:
        # Match stroke direction before comparing shape or learning variation axes.
        reference = points[cdist(flat, flat).sum(1).argmin()]
        for item in points:
            for part in parts:
                stroke = item[part]
                target = reference[part]
                if np.linalg.norm(stroke - target) > np.linalg.norm(stroke[::-1] - target):
                    stroke[:] = stroke[::-1]
        distances = cdist(flat, flat)
        medoid = distances.sum(1).argmin()
        keep = np.argsort(distances[medoid])[:max(4, int(.62 * len(paths)))]
        flat = flat[keep]
        mean = flat.mean(0)
        residual = flat - mean
        width = np.ptp(points[keep, :, 0], axis=1)
        axis = (residual * (width - width.mean())[:, None]).sum(0)
        axis /= max(.01, np.linalg.norm(axis))
        projection = residual @ axis
        _, values, vectors = np.linalg.svd(residual - projection[:, None] * axis, full_matrices=False)
        axes = np.vstack((.53 * mean + .47 * flat[0], axis * projection.std() * 1.55,
                          vectors[0] * values[0] / np.sqrt(len(flat)) * 1.3,
                          vectors[1:3] * values[1:3, None] / np.sqrt(len(flat)))).reshape(5, POINTS, 2)
    if char == "-":
        axes[0, :, 1] = .5 + (axes[0, :, 1] - axes[0, :, 1].mean()) * .4
    if char in ".:":
        axes[0, :, 0] *= .28
    for part in parts:
        if part.stop - part.start > 6:
            axes[:, part] = gaussian_filter1d(axes[:, part], .45, axis=1, mode="nearest")
    flags = np.zeros(POINTS)
    flags[bounds[:-1]] = 1
    features = np.column_stack((flags, *(np.rint(a * 4096) for a in axes)))
    if not np.isfinite(features).all() or np.abs(features).max() > 32767:
        raise ValueError(f"Invalid stroke range: {char}")
    return features.astype("<i2")


def export(source, path):
    letters = samples(source)
    with atomic_write(path) as stream:
        stream.write(b"PEN1")
        for char in map(chr, range(33, 127)):
            if not letters[char] and char not in SYMBOLS:
                raise ValueError(f"Missing UJI samples for {char}")
            stream.write(fit(char, letters[char]).tobytes())
