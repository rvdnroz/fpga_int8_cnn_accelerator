import json

import numpy as np
import pytest
import torch
import torch.nn.functional as F

from python.export.int8 import digest, hex_words, readback
from python.ptq import FOLDER, METRICS, VECTORS
from python.reference.int8 import correlate, infer, multiplier, quantize, requantize, scale


def test_rounding_and_limits():
    assert scale(np.zeros(4)) == 1
    assert quantize([-128, -1.5, -.5, 0, .5, 1.5, 128], 1).tolist() == [
        -127, -2, -1, 0, 1, 2, 127]
    assert requantize([-3, -1, 0, 1, 3], 1, 1).tolist() == [-2, -1, 0, 1, 2]
    assert requantize([-128, -1, 64], 2, 0).tolist() == [-127, -2, 127]
    assert requantize([-2**31, 2**31-1], 2**31-1, 62).tolist() == [-1, 1]
    for s in (-1, 63):
        with pytest.raises(ValueError):
            requantize([1], 1, s)
    assert hex_words(np.array([-1, -127], dtype="i1")) == b"ff\n81\n"
    assert hex_words(np.array([-2], dtype="<i4")) == b"fffffffe\n"


def test_correlation():
    x = np.array([[[[-128, 2], [3, 4]]]], dtype="i1")
    w = np.array([[[[-128, 1], [-1, 2]]]], dtype="i1")
    assert correlate(x, w, np.array([-5], dtype="i4")).item() == 16386


def test_vectors():
    metrics = json.loads(METRICS.read_text())
    assert metrics["loss_percentage_points"] <= 2
    assert digest(VECTORS.read_bytes()) == metrics["vectors_sha256"]
    assert digest((FOLDER / "manifest.json").read_bytes()) == metrics["manifest_sha256"]
    layers = readback(FOLDER)
    assert (FOLDER / "model.bin").stat().st_size == 2412
    with np.load(VECTORS) as data:
        assert len(np.unique(data["index"])) == 100
        assert (np.bincount(data["label"]) == 10).all()
        trace = infer(data["input"], layers)
        for name, value in trace.items():
            np.testing.assert_array_equal(value, data[name], strict=True)

        # Independent convolution and pooling path. Integer sums fit exactly in FP64.
        x = torch.tensor(data["input"], dtype=torch.float64)
        for name in ("conv1", "conv2"):
            w, b, p = layers[name]
            assert multiplier(p["ratio"]) == (p["M"], p["S"])
            assert p["absolute_error"] <= 0.5 / (1 << p["S"])
            acc = F.conv2d(x, torch.tensor(w).double(), torch.tensor(b).double())
            np.testing.assert_array_equal(acc.numpy(), data[name + "_acc"])
            product = acc.long().relu() * p["M"]
            half = (1 << p["S"]) // 2
            out = ((product + half) >> p["S"]).clamp(max=127)
            np.testing.assert_array_equal(out.numpy(), data[name])
            x = F.max_pool2d(out.double(), 2)
            np.testing.assert_array_equal(x.numpy(), data["pool" + name[-1]])
        w, b, _ = layers["fc"]
        logits = F.linear(x.flatten(1), torch.tensor(w).double(), torch.tensor(b).double())
        np.testing.assert_array_equal(logits.numpy(), data["logits"])
        np.testing.assert_array_equal(logits.argmax(1).numpy(), data["prediction"])
