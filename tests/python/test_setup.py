import importlib
import json
from pathlib import Path

import pytest
import torch
from torch import nn


@pytest.mark.parametrize("name", ["numpy", "torch", "torchvision", "pytest", "serial"])
def test_import(name):
    importlib.import_module(name)


def test_tinycnn():
    path = Path(__file__).resolve().parents[2] / "configs/tinycnn_v1.json"
    cfg = json.loads(path.read_text(encoding="utf-8"))
    assert cfg["input_chw"] == [1, 28, 28]
    x = torch.zeros(1, *cfg["input_chw"])
    weights = biases = macs = 0
    shapes = []
    for channels in cfg["conv_channels"]:
        conv = nn.Conv2d(x.size(1), channels, **cfg["conv"])
        x = conv(x).relu()
        shapes.append(tuple(x.shape[1:]))
        weights += conv.weight.numel()
        biases += conv.bias.numel()
        macs += conv.weight.numel() * x.size(2) * x.size(3)
        x = nn.MaxPool2d(**cfg["pool"])(x)
        shapes.append(tuple(x.shape[1:]))
    assert shapes == [(4, 26, 26), (4, 13, 13), (8, 11, 11), (8, 5, 5)]
    dense = nn.Linear(x.numel(), cfg["classes"])
    logits = dense(x.flatten(1))
    assert logits.shape == (1, 10)
    assert logits.argmax(dim=1).shape == (1,)
    assert weights + dense.weight.numel() == 2324
    assert biases + dense.bias.numel() == 22
    assert macs + dense.weight.numel() == 61184
