import os, sys, argparse
import numpy as np

BASE = os.path.dirname(__file__)

def load_sample(index=0, image_path=None):
    if image_path:
        # Accept raw 784-byte file or PGM (P5 28x28)
        with open(image_path, 'rb') as f:
            data = f.read()
        if len(data) >= 2 and data[:2] == b'P5':
            # skip whitespace/comments and header values
            pos = 2
            vals = []
            while len(vals) < 3:
                while pos < len(data) and data[pos].isspace(): pos += 1
                if pos >= len(data): break
                if data[pos:pos+1] == b'#':
                    while pos < len(data) and data[pos] not in b'\n': pos += 1
                    continue
                s = pos
                while pos < len(data) and not data[pos].isspace(): pos += 1
                vals.append(int(data[s:pos]))
            if pos < len(data) and data[pos].isspace(): pos += 1
            pix = np.frombuffer(data[pos:pos+784], dtype=np.uint8).reshape(28,28)
            return pix.astype(np.uint8).flatten()
        if len(data) < 784:
            raise ValueError('raw image must be at least 784 bytes')
        return np.frombuffer(data[:784], dtype=np.uint8).astype(np.uint8)

    x = np.load(os.path.join(BASE, 'data', 'x_test_100.npy'))
    y = np.load(os.path.join(BASE, 'data', 'y_test_100.npy'))
    img = (np.clip(x[index], 0, 1) * 255).astype(np.uint8)
    print('sample label =', int(y[index]))
    return img

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--port', default='COM3')
    p.add_argument('--baud', type=int, default=9600)
    p.add_argument('--index', type=int, default=0)
    p.add_argument('--image', default=None)
    args = p.parse_args()

    try:
        import serial
    except ImportError:
        print('pyserial not installed. Run: pip install pyserial')
        return 1

    img = load_sample(args.index, args.image)
    if img.size != 784:
        raise ValueError('image size must be 784')

    with serial.Serial(args.port, args.baud, timeout=1) as ser:
        print('sending 784 bytes to', args.port)
        ser.write(img.tobytes())

    print('done. Firmware should now run inference.')
    return 0

if __name__ == '__main__':
    sys.exit(main())
