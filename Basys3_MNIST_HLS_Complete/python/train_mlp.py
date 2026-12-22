"""Train a small MNIST 784-32-10 MLP using NumPy only."""
from pathlib import Path
import gzip, urllib.request
import numpy as np

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
DATA.mkdir(exist_ok=True)
BASE = "https://storage.googleapis.com/cvdf-datasets/mnist/"
FILES = {
    "train_images": "train-images-idx3-ubyte.gz",
    "train_labels": "train-labels-idx1-ubyte.gz",
    "test_images": "t10k-images-idx3-ubyte.gz",
    "test_labels": "t10k-labels-idx1-ubyte.gz",
}

def get(name):
    p = DATA / FILES[name]
    if not p.exists():
        print("Downloading", p.name)
        urllib.request.urlretrieve(BASE + p.name, p)
    with gzip.open(p, "rb") as f:
        raw = f.read()
    if "images" in name:
        return np.frombuffer(raw, np.uint8, offset=16).reshape(-1, 784).astype(np.float32) / 255.0
    return np.frombuffer(raw, np.uint8, offset=8).astype(np.int64)

def softmax(z):
    z = z - z.max(axis=1, keepdims=True)
    e = np.exp(z)
    return e / e.sum(axis=1, keepdims=True)

def main():
    xtr, ytr = get("train_images"), get("train_labels")
    xte, yte = get("test_images"), get("test_labels")
    rng = np.random.default_rng(7)
    w1 = (rng.standard_normal((784, 32)) * np.sqrt(2/784)).astype(np.float32)
    b1 = np.zeros(32, np.float32)
    w2 = (rng.standard_normal((32, 10)) * np.sqrt(2/32)).astype(np.float32)
    b2 = np.zeros(10, np.float32)
    lr, batch, epochs = 0.12, 128, 8
    for ep in range(epochs):
        order = rng.permutation(len(xtr))
        for start in range(0, len(order), batch):
            ix = order[start:start+batch]
            x, y = xtr[ix], ytr[ix]
            z1 = x @ w1 + b1
            a1 = np.maximum(z1, 0)
            p = softmax(a1 @ w2 + b2)
            p[np.arange(len(y)), y] -= 1
            p /= len(y)
            dw2 = a1.T @ p
            db2 = p.sum(axis=0)
            da1 = p @ w2.T
            da1[z1 <= 0] = 0
            dw1 = x.T @ da1
            db1 = da1.sum(axis=0)
            w1 -= lr * dw1; b1 -= lr * db1
            w2 -= lr * dw2; b2 -= lr * db2
        pred = np.argmax(np.maximum(xte @ w1 + b1, 0) @ w2 + b2, axis=1)
        print(f"epoch {ep+1}/{epochs}: test accuracy={(pred == yte).mean()*100:.2f}%")
    np.savez(ROOT / "model_float.npz", W1=w1, b1=b1, W2=w2, b2=b2)
    np.save(DATA / "x_test_100.npy", (xte[:100] * 255).round().astype(np.uint8))
    np.save(DATA / "y_test_100.npy", yte[:100].astype(np.uint8))
    print("Created model_float.npz and data/x_test_100.npy, y_test_100.npy")

if __name__ == "__main__":
    main()
