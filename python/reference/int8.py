"""Integer TinyCNN reference. Inputs are batches in NCHW order."""
import numpy as np

MAX = 2**31 - 1


def nearest(x):
    x = np.asarray(x, dtype=np.float64)
    return np.copysign(np.floor(np.abs(x) + 0.5), x)


def scale(x):
    peak = np.abs(np.asarray(x, dtype=np.float64)).max()
    return float(peak / 127) if peak else 1.0


def quantize(x, step):
    return nearest(np.asarray(x, dtype=np.float64) / step).clip(-127, 127).astype("i1")


def multiplier(ratio):
    for shift in range(62, -1, -1):
        m = int(nearest(ratio * (1 << shift)))
        if 1 <= m <= MAX:
            return m, shift
    raise ValueError("Ratio outside representable range")


def requantize(acc, m, shift):
    if not (0 < m <= MAX and 0 <= shift <= 62):
        raise ValueError("Invalid multiplier or shift")
    product = np.asarray(acc, dtype=np.int64) * m
    if shift:
        magnitude = (np.abs(product) + (1 << (shift - 1))) >> shift
        product = np.sign(product) * magnitude
    return product.clip(-127, 127).astype("i1")


def correlate(x, w, b):
    patches = np.lib.stride_tricks.sliding_window_view(x, w.shape[-2:], axis=(-2, -1))
    return np.einsum("ncyxij,ocij->noyx", patches, w, dtype=np.int32) + b[None, :, None, None]


def pool(x):
    n, c, h, w = x.shape
    h, w = h // 2, w // 2
    return x[:, :, :2*h, :2*w].reshape(n, c, h, 2, w, 2).max(axis=(3, 5))


def infer(x, layers):
    trace = {"input": x}
    for name in ("conv1", "conv2"):
        w, b, params = layers[name]
        acc = correlate(x, w, b)
        out = requantize(acc, params["M"], params["S"]).clip(0, 127)
        x = pool(out)
        trace[name + "_acc"] = acc
        trace[name] = out
        trace["pool" + name[-1]] = x
    w, b, _ = layers["fc"]
    logits = x.reshape(len(x), -1).astype(np.int32) @ w.T.astype(np.int32) + b
    trace["logits"] = logits
    trace["prediction"] = logits.argmax(axis=1).astype("u1")
    return trace
