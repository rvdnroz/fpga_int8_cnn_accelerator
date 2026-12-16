import json
from pathlib import Path

import torch
from torch import nn

ROOT = Path(__file__).resolve().parents[2]


class TinyCNN(nn.Module):
    def __init__(self):
        super().__init__()
        cfg = json.loads((ROOT / "configs/tinycnn_v1.json").read_text())
        c1, c2 = cfg["conv_channels"]
        self.conv1 = nn.Conv2d(cfg["input_chw"][0], c1, **cfg["conv"])
        self.conv2 = nn.Conv2d(c1, c2, **cfg["conv"])
        self.pool = nn.MaxPool2d(**cfg["pool"])
        with torch.no_grad():
            features = self.features(torch.zeros(1, *cfg["input_chw"]))
        self.fc = nn.Linear(features.numel(), cfg["classes"])

    def features(self, x):
        x = self.pool(self.conv1(x).relu())
        return self.pool(self.conv2(x).relu())

    def forward(self, x):
        return self.fc(self.features(x).flatten(1))
