"""Prepare IP5 ROM images and independent readback checks."""
from pathlib import Path

import numpy as np

from .export.int8 import readback

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / "build/ip5"
MODEL = ROOT / "model_artifacts/int8"


def prepare_rom(work):
    work.mkdir(parents=True, exist_ok=True)
    layers = readback(MODEL)
    for index, key in enumerate(("weight", "bias")):
        names = ("conv1", "conv2", "fc")
        words = "".join((MODEL / f"{n}_{key}.mem").read_text() for n in names)
        (work / ("weights.mem" if index == 0 else "biases.mem")).write_text(words)
    return layers


def main():
    layers = prepare_rom(WORK)
    names = ('conv1', 'conv2', 'fc')
    for index, key in enumerate(('weight', 'bias')):
        values = np.concatenate([layers[n][index].ravel() for n in names])
        np.savetxt(WORK / f"{key}.txt", values, fmt="%d")
    with np.load(ROOT / "tests/vectors/mnist100.npz") as v:
        for i in (1, 2):
            name = f"conv{i}"
            params = layers[name][2]
            with (WORK / f"{name}.txt").open("w") as f:
                print(params["M"], params["S"], file=f)
                for a, q in zip(v[name + "_acc"][0].flat, v[name][0].flat):
                    print(a, q, file=f)
            np.savetxt(WORK / f"pool{i}.txt", v[f"pool{i}"][0].ravel(), fmt="%d")


if __name__ == "__main__":
    main()
