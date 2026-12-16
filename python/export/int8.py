"""Serialize per-layer weights and biases as binary and readmemh words."""
import hashlib
import json

import numpy as np

from ..reference.int8 import MAX, multiplier, nearest, quantize, scale


def prepare(model, scales):
    layers = {}
    step = scales["input"]
    for name in ("conv1", "conv2", "fc"):
        module = getattr(model, name)
        weights = module.weight.detach().numpy()
        sw = scale(weights)
        w = quantize(weights, sw)
        acc_step = step * sw
        bias = nearest(module.bias.detach().numpy().astype("f8") / acc_step)
        bound = w[0].size * 127**2 + np.abs(bias).max()
        if not bound <= MAX:
            raise OverflowError(name)
        params = dict(input_scale=step, weight_scale=sw, bias_scale=acc_step,
                      output_scale=acc_step, accumulator_bound=int(bound))
        if name != "fc":
            step = scales[name]
            ratio = acc_step / step
            m, s = multiplier(ratio)
            params.update(output_scale=step, M=m, S=s, ratio=ratio,
                          absolute_error=abs(ratio - m / (1 << s)))
        layers[name] = w, bias.astype("<i4"), params
    return layers


def digest(data):
    return hashlib.sha256(data).hexdigest()


def hex_words(a):
    width = a.itemsize * 2
    mask = 16**width - 1
    return "".join(f"{int(v) & mask:0{width}x}\n" for v in a.flat).encode("ascii")


def export(folder, layers, source_hash):
    folder.mkdir(parents=True, exist_ok=True)
    manifest = dict(model="tinycnn_v1", fp32_sha256=source_hash, zero_point=0,
                    activation_layout="CHW", byte_order="little", calibration="MNIST validation",
                    M_range=[1, MAX], S_range=[0, 62], layers={}, tensors={})
    blob = bytearray()
    for name, (w, b, params) in layers.items():
        manifest["layers"][name] = params
        for kind, a in (("weight", w), ("bias", b)):
            key = name + "_" + kind
            raw = a.tobytes()
            words = hex_words(a)
            (folder / (key + ".mem")).write_bytes(words)
            manifest["tensors"][key] = dict(
                offset=len(blob), length=len(raw), shape=list(a.shape), dtype=a.dtype.str,
                layout={4: "OIHW", 2: "OI", 1: "O"}[a.ndim], sha256=digest(raw),
                mem_length=len(words), mem_sha256=digest(words))
            blob.extend(raw)
    manifest.update(length=len(blob), sha256=digest(blob))
    (folder / "model.bin").write_bytes(blob)
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", newline="\n")


def readback(folder):
    manifest = json.loads((folder / "manifest.json").read_text())
    blob = (folder / "model.bin").read_bytes()
    if len(blob) != manifest["length"] or digest(blob) != manifest["sha256"]:
        raise ValueError("Invalid model.bin")
    layers = {}
    offset = 0
    for name in ("conv1", "conv2", "fc"):
        arrays = []
        for kind in ("weight", "bias"):
            key = name + "_" + kind
            meta = manifest["tensors"][key]
            raw = blob[offset:offset + meta["length"]]
            if offset != meta["offset"] or digest(raw) != meta["sha256"]:
                raise ValueError(key)
            a = np.frombuffer(raw, dtype=meta["dtype"]).reshape(meta["shape"])
            words = (folder / (key + ".mem")).read_bytes()
            if (words != hex_words(a) or len(words) != meta["mem_length"]
                    or digest(words) != meta["mem_sha256"]):
                raise ValueError(key)
            arrays.append(a)
            offset += len(raw)
        layers[name] = (*arrays, manifest["layers"][name])
    if offset != len(blob):
        raise ValueError("Trailing bytes")
    return layers
