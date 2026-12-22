"""8단계: PC 에서 Basys3 로 영상을 보내고 인식 결과를 받는다.

사용 예
  python 05_uart_send.py COM5 --index 0 --count 10
  python 05_uart_send.py COM5 --image my_digit.png
"""
import argparse
import numpy as np
import serial
from PIL import Image, ImageOps

def load_png(path):
    """손글씨 PNG 를 MNIST 형식(검은 바탕, 흰 글씨, 20x20 글자를 28x28 중앙)으로."""
    img = Image.open(path).convert("L")
    if np.array(img).mean() > 127:          # 흰 바탕이면 반전
        img = ImageOps.invert(img)
    img = img.point(lambda p: p if p > 50 else 0)
    box = img.getbbox()
    if box is None:
        raise SystemExit("글씨가 없는 영상입니다.")
    img = img.crop(box)
    img.thumbnail((20, 20))
    canvas = Image.new("L", (28, 28), 0)
    canvas.paste(img, ((28 - img.width) // 2, (28 - img.height) // 2))
    return np.array(canvas, np.uint8)

def show(pix):
    for row in pix.reshape(28, 28)[::2]:    # 세로는 한 줄씩 건너뛰어 비율 유지
        print("".join(" .:-=+*#%@"[int(p) * 10 // 256] for p in row))

def send(port, pix):
    port.reset_input_buffer()
    port.write(b"\xAA\x55" + pix.astype(np.uint8).tobytes())   # 헤더 2 + 픽셀 784
    return port.readline().decode(errors="replace").strip()

ap = argparse.ArgumentParser()
ap.add_argument("port", help="예: COM5 또는 /dev/ttyUSB1")
ap.add_argument("--index", type=int, default=0)
ap.add_argument("--count", type=int, default=1)
ap.add_argument("--image")
a = ap.parse_args()

with serial.Serial(a.port, 115200, timeout=3) as s:
    if a.image:
        p = load_png(a.image)
        show(p)
        print(send(s, p.ravel()) or "응답 없음")
    else:
        import tensorflow as tf
        (_, _), (x, y) = tf.keras.datasets.mnist.load_data()
        for i in range(a.index, a.index + a.count):
            show(x[i])
            print(f"[{i}] 정답={y[i]} 보드 응답: {send(s, x[i].ravel()) or '응답 없음'}")
