"""Run the fixed MNIST regression without masking UART failures by retrying."""
import argparse
import json
from hashlib import sha256
from time import perf_counter

import numpy as np
import serial

from .uart import Client, model_id
from ..ip5_vectors import ROOT, MODEL
from ..export.int8 import readback
from ..reference.int8 import infer


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("port")
    parser.add_argument("--output", default="build/ip9.json")
    parser.add_argument("--lanes", type=int, choices=(1, 4, 8), default=1)
    args = parser.parse_args()
    build = "ip8" if args.lanes == 1 else f"mac{args.lanes}"
    expected_cycles = {1: 77496, 4: 26186, 8: 21389}[args.lanes]
    with np.load(ROOT / "tests/vectors/mnist100.npz") as v:
        inputs = v["input"]
        indices = v["index"]
        ref = infer(inputs, readback(MODEL))
        for name in ("logits", "prediction"):
            np.testing.assert_array_equal(ref[name], v[name])
    if inputs.shape != (100, 1, 28, 28) or len(set(indices)) != 100:
        raise ValueError("Expected 100 distinct MNIST inputs")
    rows = []
    errors = []
    frames = [x.tobytes() for x in inputs]
    with serial.Serial(args.port, 115200, timeout=0.01, write_timeout=1) as port:
        client = Client(port, retries=0)
        identity = client.ping()
        if identity != model_id():
            raise RuntimeError("PONG model mismatch")
        begin = perf_counter()
        for i, pixels in enumerate(frames):
            t = perf_counter()
            try:
                prediction, logits, cycles = client.run(pixels)
            except (TimeoutError, OSError, RuntimeError) as exc:
                errors.append(dict(frame=i, error=str(exc)))
                continue
            rows.append(dict(frame=i, index=int(indices[i]), prediction=prediction,
                             logits=logits, cycles=cycles, ms=round((perf_counter()-t)*1000, 4)))
        elapsed = perf_counter()-begin
    bad_logits = sum(int(np.count_nonzero(ref["logits"][r["frame"]] != r["logits"])) for r in rows)
    bad_classes = sum(int(ref["prediction"][r["frame"]] != r["prediction"]) for r in rows)
    clocks = sorted(set(r["cycles"] for r in rows))
    times = [r["ms"] for r in rows]
    summary = dict(lanes=args.lanes, port=args.port, model_id=f"{identity:08x}", baud=115200,
                   local_fs_sha256=sha256((ROOT / f"build/{build}/impl/pnr/project.fs").read_bytes()).hexdigest(),
                   received=len(rows), uart_errors=len(errors), crc_errors=client.crc_errors,
                   logit_mismatches=bad_logits, class_mismatches=bad_classes,
                   cycles=clocks, clock_hz=27000000, elapsed_s=elapsed,
                   fps=len(rows)/elapsed, mean_ms=float(np.mean(times)) if times else None)
    print(summary)
    output = ROOT / args.output
    output.parent.mkdir(exist_ok=True, parents=True)
    output.write_text(json.dumps(dict(summary=summary, errors=errors, rows=rows)) + "\n")
    if errors or client.crc_errors or bad_logits or bad_classes or clocks != [expected_cycles]:
        raise SystemExit("Board verification failed")
    print("IP9_PASS" if args.lanes == 1 else "IP10_PASS")


if __name__ == "__main__":
    main()
