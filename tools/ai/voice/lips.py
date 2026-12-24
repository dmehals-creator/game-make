"""녹음마다 입 모양표를 만든다: assets/voice/<인물>/<대사>.ogg + 대사 글 → data/lips.json

- 글자마다 언제 소리 나는지: 이미 아는 글을 Whisper에 그대로 읽혀(강제로) 글자와 소리가 맞물리는 자리를 찾는다.
- 홀소리로 입 모양을 정한다: 아 = 크게, 오·우 = 오므림, 이·에 = 옆으로. ㅁ·ㅂ·ㅍ에서는 다문다. 소리가 작으면 덜 벌리고, 쉬는 곳에서는 다문다.
- 1초에 25칸, 칸마다 두 글자: 벌림 '0'~'9', 모양 'a'(이) · 'e'(아) · 'i'(우). 게임의 Game.voice_mouth()가 읽는다.

쓰는 법: AI_MODELS=모델폴더 python lips.py [인물[__대사] …]     (이름을 안 쓰면 모두. 끝난 것도 다시 만든다)
        … python lips.py --part 1/3   여러 갈래로 나눠 만들 때(조각은 data/lips.1of3.json) → 다 되면 python lips.py --join 3
"""
import glob, json, os, sys, warnings
warnings.filterwarnings("ignore")
import librosa, numpy as np, soundfile as sf, torch
from common import MODELS, THREADS

torch.set_num_threads(THREADS)
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
FPS = 25.0
# 홀소리 → (앞 모양, 뒤 모양): (벌림, 오므림). 겹홀소리는 앞에서 뒤로 옮겨 간다
A, EO, O, U, EU, I, E = (1.0, 0.0), (0.74, 0.15), (0.50, 1.0), (0.32, 0.95), (0.30, -0.45), (0.32, -0.95), (0.62, -0.5)
VOWEL = [(A, A), (E, E), (I, A), (I, E), (EO, EO), (E, E), (I, EO), (I, E), (O, O), (O, A), (O, E), (O, E), (I, O), (U, U), (U, EO), (U, E), (U, I), (I, U), (EU, EU), (EU, I), (I, I)]
SHUT = {6, 7, 8, 17}                       # 첫소리 ㅁ ㅂ ㅃ ㅍ
SHUT_END = {16, 17, 18, 26}                # 받침 ㅁ ㅂ ㅄ ㅍ


def load(f):
    y, r = sf.read(f); y = (y if y.ndim == 1 else y.mean(1)).astype(np.float32)
    return librosa.resample(y, orig_sr=r, target_sr=16000)


def hangul(c):
    k = ord(c) - 0xAC00
    return (k // 588, k % 588 // 28, k % 28) if 0 <= k < 11172 else None


class Ear:
    def __init__(self):
        from transformers import WhisperForConditionalGeneration, WhisperProcessor
        self.p = WhisperProcessor.from_pretrained(f"{MODELS}/whisper")
        self.m = WhisperForConditionalGeneration.from_pretrained(f"{MODELS}/whisper", dtype=torch.bfloat16, attn_implementation="eager").eval()
        self.heads = self.m.generation_config.alignment_heads

    @torch.inference_mode()
    def align(self, y, text):
        """글자마다 [시작, 끝] 초"""
        tk = self.p.tokenizer
        feat = self.p(y, sampling_rate=16000, return_tensors="pt").input_features.to(torch.bfloat16)
        head = tk.convert_tokens_to_ids(["<|startoftranscript|>", "<|ko|>", "<|transcribe|>", "<|notimestamps|>"])
        ids = tk(" " + text, add_special_tokens=False).input_ids
        dec = torch.tensor([head + ids + [tk.eos_token_id]])
        out = self.m(input_features=feat, decoder_input_ids=dec, output_attentions=True)
        n = int(np.ceil(len(y) / 16000 * 50))
        w = torch.stack([out.cross_attentions[l][0, h] for l, h in self.heads]).float()[:, len(head) - 1:-1, :n]      # 머리, 토큰, 시간
        w = w / w.norm(dim=-2, keepdim=True).clamp(min=1e-6)
        c = -((w - w.mean((-2, -1), keepdim=True)) / w.std((-2, -1), keepdim=True).clamp(min=1e-6)).mean(0).numpy()
        t = dtw(c) / 50.0                                                    # 토큰마다 시작하는 때(끝 하나 더)
        # 토큰 → 글자: 앞에서부터 이어 풀며 몇 글자가 됐는지 센다
        cnt = [0] + [len(tk.decode(ids[:i + 1]).replace("\ufffd", "").strip()) for i in range(len(ids))]
        pos = np.interp(np.arange(len(text) + 1), *mono(cnt, t[:len(cnt)]))
        return pos


    def align_many(self, clips):
        """[(소리, 글), …] → 글자 자리들. 짧은 녹음 여럿을 0.5초씩 띄워 이어 한 번에 듣는다(28초까지)"""
        gap = np.zeros(8000, np.float32); ys, ts, at = [], "", []
        for y, t in clips:
            at.append((sum(len(v) for v in ys) / 16000, len(ts))); ys += [y, gap]; ts += t + " "
        pos = self.align(np.concatenate(ys), ts.rstrip())
        out = []
        for (s, c), (y, t) in zip(at, clips):
            p = pos[c:c + len(t) + 1] - s
            out.append(np.maximum.accumulate(np.clip(p, 0, len(y) / 16000)))
        return out


def mono(xs, ts):
    """같은 글자 수가 겹치면(바이트 토큰) 처음 것만 남긴다"""
    X, Y = [], []
    for x, t in zip(xs, ts):
        if not X or x > X[-1]:
            X.append(x); Y.append(t)
    return X, Y


def dtw(c):
    n, m = c.shape; D = np.full((n + 1, m + 1), np.inf); D[0, 0] = 0; T = np.zeros((n + 1, m + 1), np.int8)
    for j in range(1, m + 1):
        for i in range(1, n + 1):
            k = int(np.argmin((D[i - 1, j - 1], D[i, j - 1], D[i - 1, j]))) if i > 1 or j > 1 else 0
            D[i, j] = c[i - 1, j - 1] + (D[i - 1, j - 1], D[i, j - 1], D[i - 1, j])[k]; T[i, j] = k
    i, j = n, m; st = np.zeros(n + 1); st[n] = m
    while i > 0 and j > 0:
        st[i - 1] = j - 1
        if T[i, j] == 0: i -= 1; j -= 1
        elif T[i, j] == 1: j -= 1
        else: i -= 1
    return st


def track(y, text, pos):
    """소리와 글자 자리 → 25칸/초의 (벌림, 오므림)"""
    n = max(2, int(np.ceil(len(y) / 16000 * FPS)))
    hop = 160; e = np.sqrt(np.convolve(y ** 2, np.ones(400) / 400, "same")[::hop] + 1e-10)
    db = 20 * np.log10(e); top = np.percentile(db, 95)
    loud = np.clip((db - (top - 30)) / 30, 0, 1)                             # 0(고요) ~ 1(가장 큰 소리), 1초 100칸
    f = np.zeros((len(loud), 2)); ck = np.arange(len(loud)) / 100.0
    # 글자 자리가 소리 없는 곳에 걸치면 소리 있는 데로 당긴다
    for i, ch in enumerate(text):
        h = hangul(ch)
        if h is None: continue
        a, b = float(pos[i]), float(pos[i + 1])
        b = max(b, a + 0.07)
        # 뒤에 쉼표·마침표나 빈칸이 있으면 소리가 있는 데까지만
        on = (ck >= a) & (ck < b) & (loud > 0.25)
        if on.sum() >= 4: a, b = ck[on][0], ck[on][-1] + 0.01
        k = (ck >= a) & (ck < b)
        if not k.any(): continue
        u = np.clip((ck[k] - a) / max(0.05, b - a), 0, 1)
        p, q = VOWEL[h[1]]; mix = np.clip((u - 0.30) / 0.30, 0, 1)[:, None]
        v = np.array(p) * (1 - mix) + np.array(q) * mix
        if h[0] in SHUT: v[:, 0] *= np.clip((u * (b - a) - 0.035) / 0.05, 0, 1)            # 입술을 붙였다 뗀다
        elif h[0] in (9, 10, 12, 13, 14): v[:, 0] = np.minimum(v[:, 0], 0.22 + np.clip(u * (b - a) / 0.09, 0, 1))
        if h[2] in SHUT_END: v[:, 0] *= np.clip(((1 - u) * (b - a) - 0.02) / 0.05, 0, 1)
        f[k] = v
    f[:, 0] *= 0.42 + 0.58 * loud                                            # 크게 말할수록 크게 벌린다
    f[loud < 0.12] = 0
    # 입은 뚝뚝 끊겨 움직이지 않는다
    g = np.exp(-0.5 * (np.arange(-6, 7) / 2.2) ** 2); g /= g.sum()
    s = np.stack([np.convolve(f[:, c], g, "same") for c in (0, 1)], 1)
    at = np.minimum((np.arange(n) / FPS * 100).round().astype(int), len(s) - 1)
    return s[at]


def pack(s):
    o = np.clip((s[:, 0] * 9).round(), 0, 9).astype(int); r = np.clip((s[:, 1] * 4).round(), -4, 4).astype(int)
    return "".join(chr(48 + a) + chr(101 + b) for a, b in zip(o, r))


def join(n):
    """조각 n개를 한 표로 모은다"""
    V = json.load(open(os.path.join(ROOT, "data", "voices.json"), encoding="utf-8")); out = {}
    ps = [os.path.join(ROOT, "data", f"lips.{i + 1}of{n}.json") for i in range(n)]
    for p in ps:
        for c, v in json.load(open(p)).items(): out.setdefault(c, {}).update(v)
    out = {c: dict(sorted(out[c].items())) for c in sorted(out) if c in V}
    json.dump(out, open(os.path.join(ROOT, "data", "lips.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    for p in ps: os.remove(p)
    print("입 모양표", sum(len(v) for v in out.values()))


def main(only, part=None):
    V = json.load(open(os.path.join(ROOT, "data", "voices.json"), encoding="utf-8"))
    fp = os.path.join(ROOT, "data", "lips.%dof%d.json" % part if part else "lips.json")
    out = json.load(open(fp)) if os.path.exists(fp) and only and not part else {}
    ear = Ear(); n = 0; far = []; jobs = []
    files = sorted(glob.glob(os.path.join(ROOT, "assets", "voice", "*", "*.ogg")))
    if part: files = files[len(files) * (part[0] - 1) // part[1]:len(files) * part[0] // part[1]]
    for f in files:
        c, k = f.split(os.sep)[-2], os.path.splitext(os.path.basename(f))[0]
        t = V.get(c, {}).get("lines", {}).get(k)
        if t is None or (only and c not in only and f"{c}__{k}" not in only): continue
        y = load(f); jobs.append((c, k, y / max(1e-3, np.abs(y).max()) * 0.7, t))
    while jobs:
        go, sec = [], 0.0
        while jobs and len(go) < 8 and (not go or sec + len(jobs[0][2]) / 16000 + 0.5 < 27):
            go.append(jobs.pop(0)); sec += len(go[-1][2]) / 16000 + 0.5
        for (c, k, y, t), pos in zip(go, ear.align_many([(j[2], j[3]) for j in go])):
            d = np.diff(pos)
            if max([d[i] for i, ch in enumerate(t) if hangul(ch)], default=0) > 1.2: far.append(f"{c}__{k}")
            out.setdefault(c, {})[k] = pack(track(y, t, pos)); n += 1
        if n % 40 < len(go): print(n, flush=True)
    out = {c: {k: out[c][k] for k in sorted(out[c]) if k in V.get(c, {}).get("lines", {})} for c in sorted(out) if c in V}
    json.dump(out, open(fp, "w"), ensure_ascii=False, separators=(",", ":"))
    print("입 모양표", sum(len(v) for v in out.values()), "· 새로", n, "· 길게 늘어진 글자가 있는 것", far)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["--join"]: join(int(a[1]))
    elif a[:1] == ["--part"]: main([], tuple(int(v) for v in a[1].split("/")))
    else: main(a)
