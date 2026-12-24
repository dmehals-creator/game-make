"""목소리가 글로 적은 사람됨·감정과 얼마나 맞는가: match.py 폴더… [-- 이름 앞머리…]  → 폴더/match.npz(소리의 지문)와 표

VoiceCLAP-Commercial(laion/voiceclap-commercial, CC BY 4.0, 상업에 써도 되는 자료로만 배움)로 잰다. 재는 데만 쓰고 게임에는 넣지 않는다.
한 문장과의 닮음은 녹음 품질에 흔들리므로, 뜻이 반대인 두 묶음과의 닮음의 차이를 축으로 삼는다.
눈금은 나이를 아는 실제 사람 62명의 말소리(Mozilla Common Voice 22, CC0)로 맞췄다 — 나이와의 상관 0.62. 앞서 쓰던 귀(traits.py의 age)는
이 사람들의 나이를 거의 가르지 못했다. 나이는 살, 나머지는 보통 사람에서 몇 표준편차 벗어났는지.
"""
import glob, os, sys, warnings
warnings.filterwarnings("ignore")
import numpy as np, soundfile as sf, torch
from common import MODELS, THREADS
torch.set_num_threads(THREADS)

AXES = {
    "나이": (["An elderly man speaking.", "An old man's voice.", "A very old man with a frail, shaky, trembling voice.", "A senior citizen speaking slowly with an aged voice.", "The speaker is an 80-year-old man."],
             ["A young man speaking.", "A young man's voice in his twenties.", "A young adult male with a fresh, bright voice.", "The speaker is a 20-year-old man.", "A teenage boy speaking."]),
    "떨림": (["A frail, shaky, quavering, trembling voice.", "A thin, creaky, wavering old voice."], ["A strong, steady, robust voice.", "A firm and stable voice."]),
    "걸걸": (["A rough, gravelly, hoarse, raspy voice.", "A husky, grating, sandpaper voice."], ["A clean, smooth, clear voice.", "A soft, silky, polished voice."]),
    "굵기": (["A deep, thick, heavy, booming voice.", "A big burly man with a massive chest voice."], ["A thin, light, high-pitched voice.", "A small, slender man with a light voice."]),
    "용맹": (["A mighty warrior roaring a heroic battle cry.", "A fierce, fearless, powerful commander shouting."], ["A timid, meek, weak man mumbling.", "A shy, hesitant speaker."]),
    "호탕": (["A boisterous man laughing heartily.", "A jolly, rowdy, cheerful drinker joking loudly."], ["A cold, solemn, serious man.", "A stiff and formal speaker."]),
    "슬픔": (["He is crying, grieving, his voice breaking.", "A sorrowful, mournful, heartbroken voice."], ["He is cheerful and happy.", "An upbeat, joyful voice."]),
    "분노": (["He is furious, shouting in rage.", "An angry, enraged voice."], ["He is calm and gentle.", "A peaceful, kind voice."]),
    "연기": (["A dramatic theatrical performance full of emotion by a voice actor.", "Intense, expressive acting."], ["A flat, monotone reading.", "Someone reading a text aloud without emotion."]),
    "차분": (["A calm, composed, collected speaker.", "A quiet, wise, measured voice."], ["An agitated, excited speaker.", "A frantic voice."])}
# 실제 사람 62명의 평균과 퍼짐, 나이 직선(값 = a + b·나이)
CAL = {"나이": (.0322, .0406), "떨림": (-.053, .04), "걸걸": (.1081, .0515), "굵기": (-.0211, .0239), "용맹": (-.0338, .0576),
       "호탕": (.0217, .0608), "슬픔": (.0211, .078), "분노": (-.0519, .0957), "연기": (-.0414, .0523), "차분": (.0394, .0737)}
AGE = (-.033504, .001194)


class Matcher:
    def __init__(self):
        p = os.path.join(MODELS, "vclap"); sys.path.insert(0, p)
        from modeling_voiceclap import VoiceCLAPSmall
        from transformers import BertTokenizerFast
        self.m = VoiceCLAPSmall.from_pretrained(p, local_files_only=True).eval()
        self.t = BertTokenizerFast(tokenizer_file=os.path.join(p, "tokenizer.json"), do_lower_case=True)

    @torch.inference_mode()
    def text(self, ls):
        t = self.t(ls, padding=True, truncation=True, return_tensors="pt")
        return self.m.encode_text(t["input_ids"], attention_mask=t["attention_mask"]).numpy()

    @torch.inference_mode()
    def sound(self, f):
        y, r = sf.read(f); y = (y if y.ndim == 1 else y.mean(1)).astype(np.float32)
        if r != 16000:
            import librosa
            y = librosa.resample(y, orig_sr=r, target_sr=16000)
        y = y / max(1e-3, float(np.abs(y).max())) * 0.7
        return self.m.encode_waveform(torch.from_numpy(y))[0].numpy()

    def axes(self):
        q = os.path.join(MODELS, "vclap", "axes.npz")
        if os.path.exists(q):
            z = np.load(q)
            if list(z.files) == list(AXES): return {k: z[k] for k in AXES}
        a = {k: self.text(p).mean(0) - self.text(n).mean(0) for k, (p, n) in AXES.items()}
        np.savez(q, **a); return a


def bank(dirs, M=None):
    """폴더들의 이름 → 지문(없는 것만 새로 잰다)"""
    out = {}
    for d in dirs:
        q = f"{d}/match.npz"; R = dict(np.load(q)) if os.path.exists(q) else {}
        fs = [f for f in sorted(glob.glob(d + "/*.wav")) if os.path.splitext(os.path.basename(f))[0] not in R]
        if fs:
            M = M or Matcher()
            for f in fs: R[os.path.splitext(os.path.basename(f))[0]] = M.sound(f)
            np.savez(q, **R)
        out.update(R)
    return out


def measure(dirs):
    M = Matcher(); ax = M.axes(); out = {}
    for n, x in bank(dirs, M).items():
        r = {k: round(float((x @ v - CAL[k][0]) / CAL[k][1]), 2) for k, v in ax.items()}
        r["나이"] = round(float((x @ ax["나이"] - AGE[0]) / AGE[1])); out[n] = r
    return out


if __name__ == "__main__":
    a = sys.argv[1:]; i = a.index("--") if "--" in a else len(a); D = measure(a[:i])
    print(" " * 30 + " ".join(f"{k:>4}" for k in AXES))
    for w in a[i + 1:] or [""]:
        for n in sorted(k for k in D if k.startswith(w)): print(f"{n:30s}" + " ".join(f"{D[n][k]:6.0f}" if k == "나이" else f"{D[n][k]:6.1f}" for k in AXES))
