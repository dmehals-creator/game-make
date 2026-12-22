"""글로 적은 목소리를 새로 디자인한다(Qwen3-TTS VoiceDesign): design.py 주문.json 나갈폴더 [묶음]"""
import json, os, sys, time
import numpy as np, soundfile as sf, torch
from common import qwen, tokens
jobs = json.load(open(sys.argv[1])); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
B = int(sys.argv[3]) if len(sys.argv) > 3 else 6
jobs = [j for j in jobs if not os.path.exists(f'{out}/{j["id"]}.wav')]
m = qwen('q3vd')
for k in range(0, len(jobs), B):
    b = jobs[k:k + B]; seed = b[0].get('seed', 1) + k; torch.manual_seed(seed); np.random.seed(seed); t = time.time()
    with torch.inference_mode():
        ws, sr = m.generate_voice_design(text=[j['text'] for j in b], language=['Korean'] * len(b), instruct=[j['desc'] for j in b],
                                         max_new_tokens=tokens([j['text'] for j in b]))
    for j, w in zip(b, ws): sf.write(f'{out}/{j["id"]}.wav', np.asarray(w).squeeze(), sr)
    print([j['id'] for j in b], round(time.time() - t, 1), '초', flush=True)
