"""녹음이 쓸 만한지 재서 폴더/check.json에 적고 이상한 것만 보여 준다: check.py 폴더 [주문.json,…] [--sound | --only 이름들.json]
--sound = 받아쓰기는 하지 않고 소리만 잰다(빠름) · --only = 적어 준 것만 받아쓴다(takes.py short가 만든 폴더/short.json — 받아쓰기가 가장 오래 걸린다)
주문 파일이 없으면 voices_src.py의 대사(파일 이름 = 인물__대사 이름)로 본다. 이미 잰 파일은 건너뛴다.
err 받아쓰기와 다른 비율(Whisper) · mos 자연스러움(UTMOS, 5점) · f0 높낮이[10·50·90%] · sec 길이 · rate 1초에 읽은 글자"""
import glob, json, os, re, sys, warnings
warnings.filterwarnings('ignore')
import librosa, numpy as np, soundfile as sf, torch
from common import MODELS, THREADS, syl, voices
torch.set_num_threads(THREADS)
ARG = sys.argv[1:]; SOUND_ONLY = '--sound' in ARG; ONLY = None
if SOUND_ONLY: ARG.remove('--sound')
if '--only' in ARG: k = ARG.index('--only'); ONLY = set(json.load(open(ARG[k + 1]))); del ARG[k:k + 2]
d = ARG[0]; M = voices()
if len(ARG) > 1: T = {j['id']: j['text'] for f in ARG[1].split(',') for j in json.load(open(f))}
else: T = {f'{c}__{k}': t for c, v in M.V.items() for k, t in v[1].items()}
cf = f'{d}/check.json'; R = json.load(open(cf)) if os.path.exists(cf) else {}
name = lambda f: os.path.splitext(os.path.basename(f))[0]
fs = [f for f in sorted(glob.glob(d + '/*.wav')) if name(f) in T and R.get(name(f), {}).get('mt') != os.path.getmtime(f)]


def load(f):
    y, sr = sf.read(f); y = (y if y.ndim == 1 else y.mean(1)).astype(np.float32)
    return librosa.resample(y, orig_sr=sr, target_sr=16000)


def pitch(y):
    fr = librosa.util.frame(y, frame_length=1024, hop_length=160).T * np.hanning(1024)
    e = (fr ** 2).sum(1); sp = np.abs(np.fft.rfft(fr[e > e.max() * 0.02], 4096)) ** 2
    ac = np.fft.irfft(sp, axis=1); ac /= ac[:, :1]; a = ac[:, 32:266] * np.linspace(1.0, 0.92, 234)
    k = a.argmax(1); g = a.max(1) > 0.45
    return np.percentile(16000 / (k[g] + 32), [10, 50, 90]).round().astype(int).tolist() if g.sum() > 5 else [0, 0, 0]


# 웃음·한숨·신음은 받아쓰기가 제멋대로 적거나 빼먹으므로 양쪽에서 걷어 내고 견준다
SOUND = re.compile(r'(?<![가-힣])(?:(?:으|우)?[하허호후흐히크클킥큭흑끄]{2,}|아아+|으아+|어어+|크윽|으윽|에잇|에이|허어+|하아+|후우+|하|허|흠+|음+|흥|쯧+)(?![가-힣])')


def norm(s): return re.sub(r'[^0-9A-Za-z가-힣]', '', SOUND.sub(' ', s))


def jamo(s):
    out = []
    for ch in s:
        c = ord(ch) - 0xAC00
        out += [('i', c // 588), ('m', c % 588 // 28), ('f', c % 28)] if 0 <= c < 11172 else [ch]
    return out


def align(a, b):
    """a의 자모마다 틀린 만큼, 끼어든 것은 앞 자모에 얹는다"""
    n, m = len(a), len(b); D = np.zeros((n + 1, m + 1), int); D[:, 0] = range(n + 1); D[0] = range(m + 1)
    for i in range(1, n + 1):
        for j in range(1, m + 1): D[i, j] = min(D[i - 1, j] + 1, D[i, j - 1] + 1, D[i - 1, j - 1] + (a[i - 1] != b[j - 1]))
    e = np.zeros(n + 1); i, j = n, m
    while i or j:
        if i and j and D[i, j] == D[i - 1, j - 1] + (a[i - 1] != b[j - 1]): e[i - 1] += a[i - 1] != b[j - 1]; i -= 1; j -= 1
        elif i and D[i, j] == D[i - 1, j] + 1: e[i - 1] += 1; i -= 1
        else: e[max(0, i - 1)] += 1; j -= 1
    return e[:n]


if fs:
    u = torch.jit.load(f'{MODELS}/utmos/utmos_cpu.jit', map_location='cpu').eval()
    for f in fs:
        i = name(f); y = load(f)
        with torch.inference_mode(): mos = float(u(torch.tensor((np.clip(y, -1, 1) * 32767).astype(np.int16)).unsqueeze(0)))
        R[i] = dict(mt=os.path.getmtime(f), sec=round(len(y) / 16000, 2), rate=round(syl(T[i]) / max(0.1, len(y) / 16000), 1), mos=round(mos, 2), f0=pitch(y))
    del u; json.dump(R, open(cf, 'w'), ensure_ascii=False, indent=0)
need = [] if SOUND_ONLY else [f for f in sorted(glob.glob(d + '/*.wav')) if name(f) in T and 'err' not in R[name(f)] and (ONLY is None or name(f) in ONLY)]
if need:
    Y = {}
    for f in need: y = load(f); Y[name(f)] = y / max(1e-3, np.abs(y).max()) * 0.6
    from transformers import WhisperForConditionalGeneration, WhisperProcessor
    pr = WhisperProcessor.from_pretrained(f'{MODELS}/whisper')
    w = WhisperForConditionalGeneration.from_pretrained(f'{MODELS}/whisper', dtype=torch.bfloat16).eval()
    # 짧은 녹음 여럿을 이어 한꺼번에 받아쓴다. 끝의 말을 통째로 빼먹는 일이 있어 크게 틀린 것은 하나씩 다시 듣는다.
    todo = []; cur = []; L = 0.0
    for i, y in Y.items():
        if cur and (L + len(y) / 16000 > 27 or len(cur) >= 7): todo.append(cur); cur = []; L = 0.0
        cur.append((i, y)); L += len(y) / 16000 + 0.7
    todo.append(cur); again = set()
    while todo:
        p = todo.pop(0); x = np.concatenate([np.concatenate([y, np.zeros(11200, np.float32)]) for _, y in p])
        inp = pr(x, sampling_rate=16000, return_tensors='pt')
        with torch.inference_mode():
            o = w.generate(inp.input_features.to(torch.bfloat16), attention_mask=torch.ones(1, 3000, dtype=torch.long), language='ko', task='transcribe', max_new_tokens=400)
        hyp = pr.batch_decode(o, skip_special_tokens=True)[0].strip(); a = []; span = []
        for i, _ in p: j = jamo(norm(T[i])); span.append((len(a), len(a) + len(j))); a += j
        e = align(a, jamo(norm(hyp)))
        for (i, y), (s0, s1) in zip(p, span):
            R[i]['err'] = round(float(e[s0:s1].sum()) / max(1, s1 - s0), 3)
            if len(p) == 1: R[i]['heard'] = hyp
            if len(p) > 1 and R[i]['err'] > 0.12 and i not in again: again.add(i); todo.append([(i, y)])
        json.dump(R, open(cf, 'w'), ensure_ascii=False, indent=0)
med = {}
for i, r in R.items(): med.setdefault(i.split('__')[0], []).append(r['f0'][1])
bad = []
for i, r in sorted(R.items()):
    if i not in T: continue
    m = np.median(med[i.split('__')[0]]); why = []
    if r.get('err', 0) > 0.12: why.append(f"틀림 {r['err']} “{r.get('heard', '')}”")
    if r['mos'] < 2.4: why.append(f"부자연 {r['mos']}")
    if r['f0'][1] and (r['f0'][1] > m * 1.45 or r['f0'][1] < m * 0.62): why.append(f"높이 {r['f0'][1]} (보통 {m:.0f})")
    if r['rate'] < 1.9 or r['rate'] > 9.0: why.append(f"빠르기 {r['rate']}")
    if why: bad.append(i.split('__', 1)); print(i, '|', T[i], '|', ' · '.join(why))
json.dump(bad, open(f'{d}/again.json', 'w'), ensure_ascii=False)
print(f"잰 것 {len(R)} · 이상한 것 {len(bad)} · 자연스러움 가운데값 {np.median([r['mos'] for r in R.values()]):.2f} · 틀림 가운데값 {np.median([r.get('err', 0) for r in R.values()]):.3f}")
