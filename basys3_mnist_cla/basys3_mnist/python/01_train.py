"""1단계: Keras로 MLP(784-32-10)를 학습한다."""
from pathlib import Path
import numpy as np
import tensorflow as tf

BUILD = Path(__file__).resolve().parent.parent / "build"
BUILD.mkdir(exist_ok=True)

# 같은 결과가 다시 나오도록 난수 고정
tf.keras.utils.set_random_seed(1)

# 픽셀 0~255 -> 0.0~1.0 로 정규화하고 28x28 을 784 개 1차원으로 편다
(x_tr, y_tr), (x_te, y_te) = tf.keras.datasets.mnist.load_data()
x_tr = x_tr.reshape(-1, 784).astype(np.float32) / 255.0
x_te = x_te.reshape(-1, 784).astype(np.float32) / 255.0

model = tf.keras.Sequential([
    tf.keras.Input(shape=(784,)),
    tf.keras.layers.Dense(32, activation="relu"),   # 은닉층
    tf.keras.layers.Dense(10),                      # 출력층(logit). softmax 없음
])
model.compile(
    optimizer="adam",
    loss=tf.keras.losses.SparseCategoricalCrossentropy(from_logits=True),
    metrics=["accuracy"],
)
model.fit(x_tr, y_tr, epochs=10, batch_size=128, validation_split=0.1, verbose=2)
_, acc = model.evaluate(x_te, y_te, verbose=0)
print(f"float 모델 테스트 정확도: {acc:.4f}")
model.save(BUILD / "mnist_mlp.keras")
