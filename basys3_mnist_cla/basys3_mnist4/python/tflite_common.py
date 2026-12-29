"""TFLite 실행 공통 함수 (03, 04 단계에서 사용)."""
from pathlib import Path
import numpy as np
import tensorflow as tf

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"
SRC = ROOT / "src"

def load_interpreter():
    # BUILTIN_REF: 최적화 커널 대신 기준(reference) 커널 사용 -> 비교 기준이 명확해진다
    it = tf.lite.Interpreter(
        model_path=str(BUILD / "mnist_int8.tflite"),
        experimental_op_resolver_type=tf.lite.experimental.OpResolverType.BUILTIN_REF,
    )
    it.allocate_tensors()
    return it

def load_test_q():
    """테스트 영상을 int8 로 변환. scale=1/255, zp=-128 이므로 q = pixel - 128."""
    (_, _), (x, y) = tf.keras.datasets.mnist.load_data()
    q = (x.reshape(-1, 784).astype(np.int16) - 128).astype(np.int8)
    return x.reshape(-1, 784), q, y

def run_tflite(it, q):
    inp = it.get_input_details()[0]["index"]
    out = it.get_output_details()[0]["index"]
    res = np.empty((len(q), 10), np.int8)
    for i in range(len(q)):
        it.set_tensor(inp, q[i:i + 1])
        it.invoke()
        res[i] = it.get_tensor(out)[0]
    return res
