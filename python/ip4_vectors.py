"""Generate synchronous memory contents and expected IP4 transactions."""
import numpy as np

from .export.int8 import readback
from .ptq import FOLDER, ROOT, VECTORS

WORK = ROOT / "build/ip4"


def save(name, values, bits):
    with (WORK / name).open("w") as f:
        for value in values.flat:
            print(format(int(value) % (1 << bits), "x"), file=f)


def main():
    WORK.mkdir(parents=True, exist_ok=True)
    model = readback(FOLDER)
    with np.load(VECTORS) as v, (WORK / "reads.txt").open("w") as trace:
        for name, source in (("conv1", "input"), ("conv2", "pool1")):
            a = v[source][0]
            w, b, _ = model[name]
            acc = v[name + "_acc"][0]
            save(name + ".a", a, 8)
            save(name + ".w", w, 8)
            save(name + ".b", b, 32)
            save(name + ".acc", acc, 32)
            indices = np.arange(a.size).reshape(w.shape[1], acc.shape[-2]+2, acc.shape[-1]+2)
            windows = np.lib.stride_tricks.sliding_window_view(indices, (3, 3), axis=(1, 2))
            weights = np.arange(w.size).reshape(w.shape)
            for oc, row, col in np.ndindex(acc.shape):
                for ai, wi in zip(windows[:, row, col].flat, weights[oc].flat):
                    print(ai, wi, file=trace)


if __name__ == "__main__":
    main()
