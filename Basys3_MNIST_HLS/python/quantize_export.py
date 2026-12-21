import os, json, numpy as np, math

BASE = os.path.dirname(__file__)
m = np.load(os.path.join(BASE,'model_float.npz'))
W1=m['W1']; b1=m['b1']; W2=m['W2']; b2=m['b2']
Xte=np.load(os.path.join(BASE,'data','x_test_100.npy'))
yte=np.load(os.path.join(BASE,'data','y_test_100.npy'))

# Quantize weights to int8 symmetric per-tensor (simple)
# Inputs are 0..1 from MNIST; scale to 0..255 uint8 for HW simplicity.
# Use int32 accumulator. Bias quantized to int32 with scale = in_scale*w_scale.

def quantize_int8(x):
    max_abs = float(np.max(np.abs(x)))
    if max_abs == 0: max_abs = 1.0
    scale = max_abs/127.0
    q = np.round(x/scale).astype(np.int32)
    q = np.clip(q, -128, 127).astype(np.int8)
    return q, scale

W1q, sW1 = quantize_int8(W1)
W2q, sW2 = quantize_int8(W2)

# For hidden layer, approximate relu output range using sample data
# Input quantization: x_q = round(x*255) (uint8)
Xq = np.round(np.clip(Xte,0,1)*255).astype(np.int32)
z1 = Xq @ W1q.astype(np.int32)  # plus bias term scaled
# bias1 in int32 domain: b1_float / ( (1/255)*sW1 ) = b1_float * 255 / sW1
b1q = np.round(b1 * 255.0 / sW1).astype(np.int32)
z1 = z1 + b1q
a1 = np.maximum(0, z1)
max_a1 = float(np.max(a1))
if max_a1 == 0: max_a1 = 1.0
sA1 = max_a1 / 127.0
A1q = np.round(a1 / sA1).astype(np.int32)
A1q = np.clip(A1q, 0, 127).astype(np.int8)

# layer2 biases: b2_float / (sA1 * sW2)
b2q = np.round(b2 / (sA1 * sW2)).astype(np.int32)

# evaluate quantized model (simulation of integer path)
def infer_q(x_uint8):
    # x_uint8: (784,) int32 0..255
    z1 = x_uint8.astype(np.int32) @ W1q.astype(np.int32) + b1q
    a1 = np.maximum(0, z1)
    a1q = np.round(a1 / sA1).astype(np.int32)
    a1q = np.clip(a1q, 0, 127).astype(np.int8)
    z2 = a1q.astype(np.int32) @ W2q.astype(np.int32) + b2q
    return int(np.argmax(z2))

pred=[]
for i in range(len(Xq)):
    pred.append(infer_q(Xq[i]))
pred=np.array(pred)
acc=float((pred==yte).mean())
print('quantized accuracy on 100-sample subset:', acc)

# export headers
out_h = os.path.join(BASE,'..','hls','src','weights_int8.h')
os.makedirs(os.path.dirname(out_h), exist_ok=True)

def c_array(name, arr, ctype):
    flat = arr.flatten()
    if ctype in ('int8_t','uint8_t'):
        vals = ','.join(str(int(v)) for v in flat)
    else:
        vals = ','.join(str(int(v)) for v in flat)
    return f"static const {ctype} {name}[{flat.size}] = {{\n{vals}\n}};\n"

with open(out_h,'w',encoding='utf-8') as f:
    f.write('#ifndef WEIGHTS_INT8_H\n#define WEIGHTS_INT8_H\n#include <stdint.h>\n\n')
    f.write('#define MNIST_IN_DIM 784\n#define MNIST_H1 32\n#define MNIST_OUT_DIM 10\n\n')
    f.write(c_array('W1_Q', W1q, 'int8_t'))
    f.write(c_array('B1_Q', b1q, 'int32_t'))
    f.write(c_array('W2_Q', W2q, 'int8_t'))
    f.write(c_array('B2_Q', b2q, 'int32_t'))
    f.write(f'static const float W1_SCALE = {sW1:.10f}f;\n')
    f.write(f'static const float W2_SCALE = {sW2:.10f}f;\n')
    f.write(f'static const float A1_SCALE = {sA1:.10f}f;\n')
    f.write(f'static const float INPUT_SCALE = 255.0f;\n')
    f.write('#endif\n')

# also export a few test samples as C header for HLS tb
x5 = (np.round(np.clip(Xte[:5],0,1)*255).astype(np.uint8))
y5 = yte[:5].astype(np.int32)
with open(os.path.join(BASE,'..','hls','tb','test_samples.h'),'w',encoding='utf-8') as f:
    f.write('#ifndef TEST_SAMPLES_H\n#define TEST_SAMPLES_H\n#include <stdint.h>\n')
    f.write('#define N_TEST_SAMPLES 5\n')
    f.write(c_array('TEST_IMAGES', x5, 'uint8_t'))
    f.write(c_array('TEST_LABELS', y5, 'int32_t'))
    f.write('#endif\n')

meta = {
 'quant_accuracy_subset_100': acc,
 'sW1': sW1, 'sW2': sW2, 'sA1': sA1,
 'input_scale': 255.0,
 'model':'784-32-10',
}
with open(os.path.join(BASE,'quant_meta.json'),'w',encoding='utf-8') as f:
    json.dump(meta,f,indent=2)
print('exported headers and meta')
