"""Feed the IP6 testbench all saved Pool2 tensors in CHW order."""
import numpy as np

from .ip5_vectors import ROOT, prepare_rom


def main():
    work = ROOT / "build/ip6"
    prepare_rom(work)
    with np.load(ROOT / "tests/vectors/mnist100.npz") as v:
        assert v["pool2"].shape == (100, 8, 5, 5)
        rows = np.column_stack((v["pool2"].reshape(100, 200),
                                v["logits"], v["prediction"]))
        np.savetxt(work / "dense.txt", rows, fmt="%d")


if __name__ == "__main__":
    main()
