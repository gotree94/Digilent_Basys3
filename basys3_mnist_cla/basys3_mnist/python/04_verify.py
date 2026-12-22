"""4단계: C 기준 모델 출력이 TFLite 와 1비트까지 같은지 10,000장으로 검사한다."""
import os
import subprocess
import numpy as np
from tflite_common import ROOT, SRC, BUILD, load_interpreter, load_test_q, run_tflite

_, q, y = load_test_q()
exe = BUILD / ("mnist_pc.exe" if os.name == "nt" else "mnist_pc")
subprocess.run(["gcc", "-O2", "-Wall", "-Wno-unknown-pragmas", "-Wno-unused-label", "-o", str(exe),
                str(SRC / "main_pc.c"), str(SRC / "mnist_core.c")], check=True)
q.tofile(BUILD / "test_q.bin")
subprocess.run([str(exe), str(BUILD / "test_q.bin"), str(BUILD / "c_out.bin")], check=True)

c_out = np.fromfile(BUILD / "c_out.bin", np.int8).reshape(-1, 10)
ref = run_tflite(load_interpreter(), q)
diff = int((c_out != ref).any(axis=1).sum())
print(f"TFLite 정확도 : {(ref.argmax(1) == y).mean():.4f}")
print(f"C 모델 정확도 : {(c_out.argmax(1) == y).mean():.4f}")
print(f"출력이 다른 영상 수: {diff} / {len(y)}")
raise SystemExit(0 if diff == 0 else 1)
