"""Symmetric per-layer INT8 weight quantization and HLS header generation."""
from pathlib import Path
import json
import numpy as np

ROOT = Path(__file__).resolve().parent
HLS = ROOT.parent / "hls"
SRC, TB = HLS / "src", HLS / "tb"
SRC.mkdir(parents=True, exist_ok=True); TB.mkdir(parents=True, exist_ok=True)

def qweights(w):
    scale = float(np.max(np.abs(w)) / 127.0)
    q = np.clip(np.rint(w / scale), -127, 127).astype(np.int8)
    return q, scale

def arr(name, a, ctype, dims):
    flat = a.reshape(-1)
    body = ", ".join(str(int(v)) for v in flat)
    return f"static const {ctype} {name}{dims} = {{{body}}};\n"

def main():
    m = np.load(ROOT / "model_float.npz")
    W1, b1, W2, b2 = [m[k].astype(np.float32) for k in ("W1","b1","W2","b2")]
    q1, s1 = qweights(W1); q2, s2 = qweights(W2)
    # hidden activation is represented as uint8: real ~= code * sA1
    x = np.load(ROOT / "data/x_test_100.npy").astype(np.float32) / 255.0
    z1 = np.maximum(x @ W1 + b1, 0)
    sA1 = max(float(z1.max()) / 255.0, 1e-12)
    # Hardware first-layer accumulator unit = (pixel code * qW1).
    # bias1 is quantized in this same accumulator unit.
    qb1 = np.rint(b1 * 255.0 / s1).astype(np.int32)
    qb2 = np.rint(b2 / (sA1 * s2)).astype(np.int32)
    inv_q24 = int(round((s1 / (255.0 * sA1)) * (1 << 24)))
    # emulate quantized network for metrics
    xcode = np.load(ROOT / "data/x_test_100.npy").astype(np.int32)
    a_code = np.empty((len(xcode), 32), np.uint8)
    for n in range(len(xcode)):
        for j in range(32):
            acc = int(qb1[j]) + sum(int(xcode[n,i])*int(q1[i,j]) for i in range(784))
            v = max(0, acc) * inv_q24
            a_code[n,j] = min(255, (v + (1<<23)) >> 24)
    logits = a_code.astype(np.int64) @ q2.astype(np.int64) + qb2
    y = np.load(ROOT / "data/y_test_100.npy")
    qacc = float((logits.argmax(axis=1) == y).mean())
    with (SRC / "weights_int8.h").open("w", encoding="utf-8", newline="\n") as f:
        f.write("#ifndef WEIGHTS_INT8_H\n#define WEIGHTS_INT8_H\n#include <stdint.h>\n")
        f.write(arr("W1", q1, "int8_t", "[784][32]"))
        f.write(arr("B1", qb1, "int32_t", "[32]"))
        f.write(arr("W2", q2, "int8_t", "[32][10]"))
        f.write(arr("B2", qb2, "int32_t", "[10]"))
        f.write("#endif\n")
    (SRC / "weights_scale.h").write_text(
        "#ifndef WEIGHTS_SCALE_H\n#define WEIGHTS_SCALE_H\n"
        f"#define A1_SCALE_INV_Q24 {inv_q24}\n#endif\n", encoding="utf-8")
    xs = np.load(ROOT / "data/x_test_100.npy")[:5]
    ys = y[:5]
    with (TB / "test_samples.h").open("w", encoding="utf-8", newline="\n") as f:
        f.write("#ifndef TEST_SAMPLES_H\n#define TEST_SAMPLES_H\n")
        f.write(arr("TEST_IMAGES", xs, "unsigned char", "[5][784]"))
        f.write(arr("TEST_LABELS", ys, "unsigned char", "[5]"))
        f.write("#endif\n")
    meta = {"sW1":s1, "sW2":s2, "sA1":sA1, "A1_SCALE_INV_Q24":inv_q24,
            "int8_test_accuracy_100":qacc, "samples":100}
    (ROOT / "quant_meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(json.dumps(meta, indent=2))
    print("Generated hls/src/weights_int8.h, weights_scale.h, hls/tb/test_samples.h")

if __name__ == "__main__":
    main()
