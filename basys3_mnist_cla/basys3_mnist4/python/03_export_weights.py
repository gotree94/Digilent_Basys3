"""3단계: TFLite 파일에서 가중치/bias/scale 을 꺼내 C 헤더로 만든다."""
import math
import numpy as np
from tflite_common import SRC, load_interpreter, load_test_q, run_tflite

it = load_interpreter()
tensors = {t["index"]: t for t in it.get_tensor_details()}
fc_ops = [op for op in it._get_ops_details() if op["op_name"] == "FULLY_CONNECTED"]
assert len(fc_ops) == 2, "이 코드는 Dense 2개 모델 전용"

def scales(idx):
    return tensors[idx]["quantization_parameters"]["scales"].astype(np.float64)

def zp(idx):
    return int(tensors[idx]["quantization_parameters"]["zero_points"][0])

def quantize_multiplier(real):
    """실수 배율을 (int32 mantissa, shift) 로 분해. real = mult / 2^31 * 2^shift"""
    frac, shift = math.frexp(real)
    mult = int(round(frac * (1 << 31)))
    if mult == (1 << 31):
        mult //= 2
        shift += 1
    return mult, shift

def c_array(ctype, name, size, values):
    v = [str(int(x)) for x in np.ravel(values)]
    body = ",\n".join("    " + ", ".join(v[i:i + 16]) for i in range(0, len(v), 16))
    return f"static const {ctype} {name}[{size}] = {{\n{body}\n}};\n"

layers = []
for op in fc_ops:
    x_i, w_i, b_i = [int(i) for i in op["inputs"]]
    y_i = int(op["outputs"][0])
    w = it.get_tensor(w_i)              # [출력수, 입력수] int8
    b = it.get_tensor(b_i)              # [출력수] int32
    ws = scales(w_i)
    if len(ws) == 1:                    # per-tensor 이면 모든 뉴런에 같은 값
        ws = np.repeat(ws, w.shape[0])
    ms = [quantize_multiplier(scales(x_i)[0] * s / scales(y_i)[0]) for s in ws]
    layers.append(dict(w=w, b=b, mult=[m for m, _ in ms], shift=[s for _, s in ms],
                       in_zp=zp(x_i), out_zp=zp(y_i)))

l1, l2 = layers
assert l1["in_zp"] == -128
h = ["/* 03_export_weights.py 가 자동 생성. 직접 수정하지 말 것 */",
     "#ifndef MODEL_WEIGHTS_H", "#define MODEL_WEIGHTS_H", "#include <stdint.h>", ""]
for n, L in (("1", l1), ("2", l2)):
    no, ni = L["w"].shape
    h += [f"#define IN{n}_ZP   ({L['in_zp']})",
          f"#define OUT{n}_ZP  ({L['out_zp']})",
          c_array("int8_t", f"W{n}", no * ni, L["w"]),
          c_array("int32_t", f"B{n}", no, L["b"]),
          c_array("int32_t", f"M{n}", no, L["mult"]),
          c_array("int8_t", f"S{n}", no, L["shift"])]
h.append("#endif")
(SRC / "model_weights.h").write_text("\n".join(h) + "\n", encoding="utf-8")

# C/HLS 테스트벤치용 정답: 테스트 영상 20장과 TFLite 출력
_, q, y = load_test_q()
n = 20
out = run_tflite(it, q[:n])
t = ["/* 자동 생성: 테스트 입력과 TFLite 기준 출력 */",
     "#ifndef TEST_VECTORS_H", "#define TEST_VECTORS_H", "#include <stdint.h>",
     f"#define N_VEC {n}",
     c_array("int8_t", "TV_IN", n * 784, q[:n]),
     c_array("int8_t", "TV_OUT", n * 10, out),
     c_array("uint8_t", "TV_LABEL", n, y[:n]), "#endif"]
(SRC / "test_vectors.h").write_text("\n".join(t) + "\n", encoding="utf-8")
print("생성: src/model_weights.h, src/test_vectors.h")
