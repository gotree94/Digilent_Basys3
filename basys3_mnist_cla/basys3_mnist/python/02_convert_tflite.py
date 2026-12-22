"""2단계: float 모델을 Full Integer(int8) TFLite 모델로 변환한다."""
from pathlib import Path
import numpy as np
import tensorflow as tf

BUILD = Path(__file__).resolve().parent.parent / "build"
model = tf.keras.models.load_model(BUILD / "mnist_mlp.keras")

(x_tr, _), (x_te, y_te) = tf.keras.datasets.mnist.load_data()
x_tr = x_tr.reshape(-1, 784).astype(np.float32) / 255.0

def representative_data():
    """활성값의 범위(min/max)를 측정할 대표 데이터. scale 이 여기서 결정된다."""
    for i in range(500):
        yield [x_tr[i:i + 1]]

conv = tf.lite.TFLiteConverter.from_keras_model(model)
conv.optimizations = [tf.lite.Optimize.DEFAULT]
conv.representative_dataset = representative_data
conv.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS_INT8]
conv.inference_input_type = tf.int8
conv.inference_output_type = tf.int8
(BUILD / "mnist_int8.tflite").write_bytes(conv.convert())
print("저장:", BUILD / "mnist_int8.tflite")
