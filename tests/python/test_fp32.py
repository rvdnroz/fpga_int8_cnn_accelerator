import hashlib
import json

import torch

from python.train_fp32 import REPORT, WEIGHTS, TinyCNN, split_indices


def test_split():
    train, val = split_indices()
    assert (len(train), len(val)) == (55000, 5000)
    assert torch.equal(torch.cat((train, val)).sort().values, torch.arange(60000))
    assert torch.equal(val, split_indices()[1])


def test_checkpoint():
    report = json.loads(REPORT.read_text())
    assert hashlib.sha256(WEIGHTS.read_bytes()).hexdigest() == report["sha256"]
    best = max(report["history"], key=lambda row: row["validation_accuracy"])
    assert report["selected_epoch"] == best["epoch"]
    assert report["validation_accuracy"] == best["validation_accuracy"]
    model = TinyCNN()
    model.load_state_dict(torch.load(WEIGHTS, weights_only=True))
    assert sum(p.numel() for p in model.parameters()) == 2346
    x = torch.zeros(2, 1, 28, 28)
    assert model.features(x).shape == (2, 8, 5, 5)
    logits = model(x)
    assert logits.shape == (2, 10)
    assert logits.dtype == torch.float32 and torch.isfinite(logits).all()
