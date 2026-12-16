"""Run from the repository root with python -m python.train_fp32."""
import hashlib
import json

import torch
from torchvision.datasets import MNIST

from .models.tinycnn import ROOT, TinyCNN

SEED = 42
BATCH = 256
EPOCHS = 8
LR = 0.003
WEIGHTS = ROOT / "model_artifacts/tinycnn_v1_fp32.pt"
REPORT = ROOT / "results/accuracy/tinycnn_v1_fp32.json"


def split_indices():
    order = torch.randperm(60000, generator=torch.Generator().manual_seed(SEED))
    return order[:55000], order[55000:]


def load_data(train):
    ds = MNIST(ROOT / "data", train=train, download=True)
    return ds.data.unsqueeze(1).float().div_(255), ds.targets


@torch.inference_mode()
def accuracy(model, x, y):
    model.eval()
    predictions = torch.cat([model(batch).argmax(1) for batch in x.split(BATCH)])
    return (predictions == y).sum().item() / len(y)


def main():
    torch.set_num_threads(4)
    torch.manual_seed(SEED)
    torch.use_deterministic_algorithms(True)
    x, y = load_data(True)
    train, val = split_indices()
    model = TinyCNN().to(memory_format=torch.channels_last)
    optimizer = torch.optim.Adam(model.parameters(), lr=LR)
    loss_fn = torch.nn.CrossEntropyLoss()
    history = []
    best = -1
    for epoch in range(1, EPOCHS + 1):
        model.train()
        total = 0.0
        for idx in train[torch.randperm(len(train))].split(BATCH):
            optimizer.zero_grad(set_to_none=True)
            loss = loss_fn(model(x[idx]), y[idx])
            loss.backward()
            optimizer.step()
            total += loss.item() * len(idx)
        score = accuracy(model, x[val], y[val])
        row = dict(epoch=epoch, train_loss=total / len(train), validation_accuracy=score)
        history.append(row)
        print(row, flush=True)
        if score > best:
            best, best_epoch = score, epoch
            torch.save(model.state_dict(), WEIGHTS)

    selected = TinyCNN()
    selected.load_state_dict(torch.load(WEIGHTS, weights_only=True))
    test = accuracy(selected, *load_data(False))
    report = dict(seed=SEED, batch_size=BATCH, epochs=EPOCHS, lr=LR,
                  optimizer="Adam", loss="CrossEntropyLoss", input="float32(pixel)/255",
                  device="cpu", threads=torch.get_num_threads(), torch=torch.__version__,
                  train_size=len(train), validation_size=len(val), test_size=10000,
                  history=history, selected_epoch=best_epoch, validation_accuracy=best,
                  test_accuracy=test, sha256=hashlib.sha256(WEIGHTS.read_bytes()).hexdigest())
    REPORT.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Selected epoch {best_epoch}, validation {best:.2%}, test {test:.2%}")


if __name__ == "__main__":
    main()
