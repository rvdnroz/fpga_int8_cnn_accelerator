from pathlib import Path

from .hardware.uart import frame, model_id
from .ip5_vectors import ROOT
from .ip7_vectors import main as prepare_core
from struct import pack
import numpy as np


def main():
    prepare_core()
    work = ROOT / "build/ip8"
    work.mkdir(parents=True, exist_ok=True)
    for name in ("weights.mem", "biases.mem", "quant_params.vh"):
        (work / name).write_bytes((ROOT / "build/ip7" / name).read_bytes())
    identity = model_id()
    (work / "model_id.vh").write_text(f"localparam [31:0] MODEL_ID = 32'h{identity:08x};\n")
    with np.load(ROOT / "tests/vectors/mnist100.npz") as v:
        request = frame(2, 513, v["input"][0].tobytes())
        result = pack("<B10iI", v["prediction"][0], *v["logits"][0], 77496)
    ping = frame(1, 1234)
    pong = frame(129, 1234, pack("<I", identity))
    cases = [
        (ping, pong),
        (frame(2, 3, b"X"), frame(255, 3, bytes([2]))),
        (request[:13], frame(255, 513, bytes([4]))),
        (request[:-1] + bytes([request[-1] ^ 1]), frame(255, 513, bytes([3]))),
        (request + ping, frame(130, 513, result)),
        (ping, pong),
    ]
    with (work / "packets.txt").open("w") as f:
        for tx, rx in cases:
            print(len(tx), len(rx), *tx, *rx, file=f)


if __name__ == "__main__":
    main()
