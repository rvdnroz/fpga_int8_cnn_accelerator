"""Generate core ROMs, quantization constants and ordered XSim checks."""
import numpy as np

from .ip5_vectors import ROOT, prepare_rom
from .reference.int8 import infer


def main(work=ROOT / "build/ip7", lanes=1):
    layers = prepare_rom(work)
    with (work / "quant_params.vh").open("w") as f:
        print(f"localparam NUM_MAC = {lanes};", file=f)
        for i in (1, 2):
            params = layers[f"conv{i}"][2]
            print(f"localparam signed [31:0] M{i} = {params['M']};", file=f)
            print(f"localparam [5:0] S{i} = {params['S']};", file=f)
    with np.load(ROOT / "tests/vectors/mnist100.npz") as saved:
        trace = infer(saved["input"], layers)
        for name, values in trace.items():
            np.testing.assert_array_equal(values, saved[name])
        assert len(trace["input"]) == 100
        with (work / "frames.txt").open("w") as f:
            for i in range(100):
                print(*trace["input"][i].flat, file=f)
                for k in ("1", "2"):
                    conv = "conv" + k
                    for a, q in zip(trace[conv + "_acc"][i].flat, trace[conv][i].flat):
                        print(a, q, file=f)
                    print(*trace["pool" + k][i].flat, file=f)
                print(*trace["logits"][i], trace["prediction"][i], file=f)


if __name__ == "__main__":
    main()
