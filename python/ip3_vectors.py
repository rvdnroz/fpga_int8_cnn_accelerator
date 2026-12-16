"""Build deterministic XSim stimuli and expected outputs for IP3."""
from itertools import product
from random import Random

import numpy as np

from .export.int8 import readback
from .ptq import FOLDER, ROOT, VECTORS
from .reference.int8 import requantize

WORK = ROOT / "build/ip3"


def mac_cases():
    # reset, clear, enable, activation, weight, bias
    yield 1, 1, 1, -128, 127, 99
    yield 0, 1, 1, -128, -128, -13
    yield 0, 0, 1, -128, -128, 77
    yield 0, 0, 0, 127, -128, 20
    yield 1, 0, 1, 2, 3, 4
    for a, w in product(range(-128, 128), repeat=2):
        yield 0, 0, 1, a, w, 17
    weights, biases, _ = readback(FOLDER)["fc"]
    with np.load(VECTORS) as vectors:
        features = vectors["pool2"][0].flatten()
        for i, row in enumerate(weights):
            yield 0, 1, 0, 0, 0, int(biases[i])
            for a, w in zip(features, row):
                yield 0, 0, 1, int(a), int(w), 0


def requant_cases():
    hi = 2**31 - 1
    for shift in range(63):
        for acc in (-2**31, -129, -128, -127, -3, -1, 0, 1, 3, 127, 128, 129, hi):
            for m in (1, hi):
                yield acc, m, shift
        if shift:
            a = 1 << min(shift - 1, 30)
            m = (1 << (shift - 1)) // a
            if m <= hi:
                yield a, m, shift
                yield -a, m, shift
    rng = Random(42)
    for _ in range(4096):
        yield rng.randint(-2**31, hi), rng.randint(1, hi), rng.randrange(63)
    with np.load(VECTORS) as vectors:
        for name in ("conv1", "conv2"):
            params = readback(FOLDER)[name][2]
            for acc in vectors[name + "_acc"][0].flat:
                yield int(acc), params["M"], params["S"]


def main():
    WORK.mkdir(parents=True, exist_ok=True)
    acc = 0
    with (WORK / "mac.txt").open("w") as f:
        for n, (rst, clear, en, a, w, b) in enumerate(mac_cases(), 1):
            acc = 0 if rst else b if clear else acc + en * a * w
            assert -2**31 <= acc < 2**31
            print(rst, clear, en, a, w, b, acc, file=f)
    with (WORK / "requant.txt").open("w") as f:
        for k, (a, m, s) in enumerate(requant_cases(), 1):
            q = int(requantize(a, m, s))
            print(a, m, s, q, max(0, q), file=f)
    (WORK / "counts.txt").write_text(f"{n} {k}\n")


if __name__ == "__main__":
    main()
