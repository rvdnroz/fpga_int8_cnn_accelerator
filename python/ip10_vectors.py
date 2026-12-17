"""Pack parallel ROM words with lane zero in the least significant bits."""
import sys
from .ip5_vectors import ROOT, MODEL, readback
from .ip7_vectors import main as prepare
from .hardware.uart import model_id


def main(n):
    if n not in (4, 8):
        raise ValueError(n)
    work = ROOT / f"build/mac{n}"
    prepare(work, n)
    layers = readback(MODEL)
    (work / "model_id.vh").write_text(f"localparam [31:0] MODEL_ID = 32'h{model_id():08x};\n")
    for index, key, bits in ((0, "w", 8), (1, "b", 32)):
        with (work / f"parallel_{key}.mem").open("w") as f:
            for name in ("conv1", "conv2", "fc"):
                values = layers[name][index]
                rows = values.reshape(len(values), -1)
                for start in range(0, len(rows), n):
                    for column in rows[start:start+n].T:
                        word = sum((int(v) % (1 << bits)) << (bits*i)
                                   for i, v in enumerate(column))
                        print(format(word, f"0{bits*n//4}x"), file=f)


if __name__ == "__main__":
    main(int(sys.argv[1]))
