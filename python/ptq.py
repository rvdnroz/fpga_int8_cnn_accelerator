"""Calibrate on validation only, then evaluate the exported integer model."""
import json

import numpy as np
import torch

from .export.int8 import digest, export, prepare, readback
from .reference.int8 import infer, quantize, scale
from .train_fp32 import ROOT, REPORT, WEIGHTS, TinyCNN, load_data, split_indices

FOLDER = ROOT / "model_artifacts/int8"
VECTORS = ROOT / "tests/vectors/mnist100.npz"
METRICS = ROOT / "results/accuracy/tinycnn_v1_int8.json"


@torch.inference_mode()
def calibrate(model):
    x = load_data(True)[0][split_indices()[1]]
    scales = {"input": scale(x.numpy())}
    for name in ("conv1", "conv2"):
        x = model.pool(getattr(model, name)(x).relu())
        scales[name] = scale(x.numpy())
    return scales


def main():
    torch.set_num_threads(4)
    fp = json.loads(REPORT.read_text())
    if digest(WEIGHTS.read_bytes()) != fp["sha256"]:
        raise ValueError("FP32 checkpoint differs from training report")
    model = TinyCNN().eval()
    model.load_state_dict(torch.load(WEIGHTS, weights_only=True))
    original = prepare(model, calibrate(model))
    export(FOLDER, original, fp["sha256"])
    layers = readback(FOLDER)
    for name, (w, b, params) in original.items():
        rw, rb, rp = layers[name]
        if not (np.array_equal(w, rw) and np.array_equal(b, rb) and params == rp):
            raise ValueError(name)

    x, y = (t.numpy() for t in load_data(False))
    inputs = quantize(x, layers["conv1"][2]["input_scale"])
    pred = np.concatenate([infer(batch, layers)["prediction"]
                           for batch in np.array_split(inputs, 100)])
    indices = np.concatenate([np.flatnonzero(y == c)[:10] for c in range(10)])
    trace = infer(inputs[indices], layers)
    np.savez_compressed(VECTORS, index=indices, label=y[indices], **trace)
    correct = int((pred == y).sum())
    score = correct / len(y)
    metrics = dict(fp32_accuracy=fp["test_accuracy"], int8_accuracy=score,
                   loss_percentage_points=round(100 * (fp["test_accuracy"] - score), 6),
                   correct=correct, total=len(y), calibration_size=5000,
                   vectors_sha256=digest(VECTORS.read_bytes()),
                   manifest_sha256=digest((FOLDER / "manifest.json").read_bytes()))
    METRICS.write_text(json.dumps(metrics, indent=2) + "\n")
    print(metrics)


if __name__ == "__main__":
    main()
