"""본 목소리로 모든 대사를 녹음한다(Qwen3-TTS Base): clone.py 본목소리.json 나갈폴더 [묶음] [씨앗]
본목소리.json = {인물: {wav, text}} — 저장소의 `tools/ai/voice_refs/refs.json`을 그대로 쓸 수 있다. 이미 있는 파일은 건너뛴다.
ONLY=목록.json 이면 그 [인물, 대사 이름]만."""
import json, os, sys, time
import numpy as np, soundfile as sf, torch
from common import qwen, syl, tokens, voices
V = voices().V; pf = sys.argv[1]; picks = json.load(open(pf)); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
B = int(sys.argv[3]) if len(sys.argv) > 3 else 20
seed = int(sys.argv[4]) if len(sys.argv) > 4 else 11
only = [tuple(x) for x in json.load(open(os.environ['ONLY']))] if os.environ.get('ONLY') else None
jobs = [(c, k, tx) for c in picks for k, tx in V[c][1].items()
        if (only is None or (c, k) in only) and not os.path.exists(f'{out}/{c}__{k}.wav')]
jobs.sort(key=lambda j: syl(j[2])); print('대사', len(jobs), flush=True)
if not jobs: sys.exit()
m = qwen('q3base'); prom = {}
for c in {j[0] for j in jobs}:
    wav = picks[c]['wav']; wav = wav if os.path.exists(wav) else os.path.join(os.path.dirname(os.path.abspath(pf)), wav)
    with torch.inference_mode():
        prom[c] = m.create_voice_clone_prompt(ref_audio=wav, ref_text=picks[c]['text'], x_vector_only_mode=False)[0]
for k in range(0, len(jobs), B):
    b = jobs[k:k + B]; torch.manual_seed(seed + k); np.random.seed(seed + k); t = time.time()
    with torch.inference_mode():
        ws, sr = m.generate_voice_clone(text=[j[2] for j in b], language=['Korean'] * len(b), voice_clone_prompt=[prom[j[0]] for j in b],
                                        max_new_tokens=tokens([j[2] for j in b]))
    tot = 0.0
    for j, w in zip(b, ws):
        w = np.asarray(w).squeeze(); sf.write(f'{out}/{j[0]}__{j[1]}.wav', w, sr); tot += len(w) / sr
    print(len(b), '줄 · 소리', round(tot, 1), '초 / 걸림', round(time.time() - t, 1), '초', flush=True)
print('CLONE DONE', flush=True)
