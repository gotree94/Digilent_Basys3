import os, json
BASE = os.path.dirname(__file__)
meta = json.load(open(os.path.join(BASE,'quant_meta.json')))
sA1 = float(meta['sA1'])
A1_INV_Q24 = int(round((1<<24) / sA1))
out = os.path.join(BASE,'..','hls','src','weights_scale.h')
os.makedirs(os.path.dirname(out), exist_ok=True)
with open(out,'w',encoding='utf-8') as f:
    f.write('#ifndef WEIGHTS_SCALE_H\n#define WEIGHTS_SCALE_H\n')
    f.write(f'#define A1_INV_Q24 {A1_INV_Q24}  /* round(2^24 / A1_SCALE), A1_SCALE={sA1:.10f} */\n')
    f.write('#endif\n')
print('A1_SCALE=', sA1, 'A1_INV_Q24=', A1_INV_Q24)
