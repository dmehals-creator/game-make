"""목소리를 귀 대신 재는 자: ear.py 폴더(또는 여러 폴더) [본목소리.json]  → 폴더/ear.json
hz 높낮이 가운데값 · 폭 높낮이가 움직이는 폭(반음, 말끝까지 밋밋하면 작다) · 무게 가슴소리(80~300Hz)와 입소리(1~4kHz)의 크기 차(dB)
탁함 쉰 소리 섞임(HNR이 낮을수록 탁하다) · 감정 emotion2vec이 들은 감정과 세기 · 닮음 본 목소리와 같은 사람으로 들리는 정도(1이 같음)
울림(voi) 소리 난 때 가운데 목청이 울린 비율 — 0.6 아래면 목소리 없이 쉰 숨소리만 들린다(늙은 목소리를 시키면 가끔 그렇게 된다)
파일은 <인물>__<대사>.wav/ogg 또는 <인물>/<대사>.ogg"""
import glob, json, os, sys, warnings
warnings.filterwarnings("ignore")
import librosa, numpy as np, parselmouth, soundfile as sf, torch
import torchaudio.compliance.kaldi as kaldi
from common import MODELS, THREADS

torch.set_num_threads(THREADS)
EMO = {"angry": "분노", "disgusted": "역겨움", "fearful": "두려움", "happy": "기쁨", "neutral": "담담", "other": "기타", "sad": "슬픔", "surprised": "놀람", "<unk>": "모름", "unknown": "모름"}


def load(f, sr=16000):
    y, r = sf.read(f); y = (y if y.ndim == 1 else y.mean(1)).astype(np.float32)
    return librosa.resample(y, orig_sr=r, target_sr=sr) if r != sr else y


def tone(y, sr=16000, female=False):
    lo, hi = (110, 520) if female else (55, 420)
    s = parselmouth.Sound(y.astype(np.float64), sr)
    f = s.to_pitch_ac(time_step=0.01, pitch_floor=lo, pitch_ceiling=hi).selected_array["frequency"]
    v = f[f > 0]
    if len(v) < 8: return dict(hz=0, span=0, low=0, hnr=0)
    # 옥타브 튐을 걷어 낸다
    med = np.median(v); v = v[(v > med * 0.55) & (v < med * 1.9)]
    st = 12 * np.log2(v / np.median(v))
    sp = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2; fr = np.fft.rfftfreq(len(y), 1 / sr)
    band = lambda a, b: 10 * np.log10(sp[(fr >= a) & (fr < b)].sum() + 1e-12)
    h = s.to_harmonicity_cc(time_step=0.01, minimum_pitch=lo).values; h = h[h > -100]
    return dict(hz=round(float(np.median(v))), span=round(float(np.percentile(st, 92) - np.percentile(st, 8)), 1), low=round(float(band(80, 300) - band(1000, 4000)), 1), hnr=round(float(np.median(h)), 1))


def voiced(y, sr=16000):
    """크게 난 곳(가장 큰 데서 22dB 안) 가운데 목청이 울린 비율"""
    s = parselmouth.Sound(y.astype(np.float64), sr); it = s.to_intensity(minimum_pitch=60, time_step=0.01)
    p = s.to_pitch_cc(time_step=0.01, pitch_floor=60, pitch_ceiling=450, voicing_threshold=0.35); v = np.nan_to_num([it.get_value(t) or -200 for t in p.xs()], nan=-200)
    loud = v > np.percentile(v, 95) - 22
    return round(float((p.selected_array["frequency"][loud] > 0).mean()), 2) if loud.any() else 0.0


class Who:
    """누구의 목소리인가(WeSpeaker ResNet293)"""
    def __init__(self):
        import onnxruntime as ort
        o = ort.SessionOptions(); o.intra_op_num_threads = THREADS
        self.s = ort.InferenceSession(glob.glob(f"{MODELS}/wespk/*.onnx")[0], o, providers=["CPUExecutionProvider"])

    def __call__(self, y):
        f = kaldi.fbank(torch.tensor(y * 32768.0).unsqueeze(0), num_mel_bins=80, frame_length=25, frame_shift=10, sample_frequency=16000, window_type="hamming", dither=0.0)
        f = f - f.mean(0, keepdim=True)
        e = self.s.run(None, {self.s.get_inputs()[0].name: f.unsqueeze(0).numpy()})[0][0]
        return e / np.linalg.norm(e)


class Heart:
    """어떤 감정으로 들리는가(emotion2vec+ large)"""
    def __init__(self):
        from funasr import AutoModel
        self.m = AutoModel(model=f"{MODELS}/e2v", disable_update=True, device="cpu", log_level="ERROR")

    def __call__(self, y):
        r = self.m.generate(torch.tensor(y), granularity="utterance", extract_embedding=False, disable_pbar=True)[0]
        return {EMO.get(l.split("/")[-1], l): round(float(s), 3) for l, s in zip(r["labels"], r["scores"]) if s > 0.02}


FEMALE = {"yuji", "piaomu", "e_facereader", "e_granny", "e_mother"}


def name(f, d):
    r = os.path.splitext(os.path.relpath(f, d))[0]
    return r.replace(os.sep, "__")


def ear(d, refs=None, emo=False):
    cf = f"{d}/ear.json"; R = json.load(open(cf)) if os.path.exists(cf) else {}
    fs = sorted(glob.glob(d + "/*.wav") + glob.glob(d + "/*/*.ogg") + glob.glob(d + "/*.ogg"))
    todo = [f for f in fs if R.get(name(f, d), {}).get("mt") != os.path.getmtime(f)]
    if todo:
        who = Who(); hrt = Heart() if emo else None; rv = {}
        for f in todo:
            i = name(f, d); c = i.split("__")[0]; y = load(f); y = y / max(1e-3, np.abs(y).max()) * 0.7
            r = dict(mt=os.path.getmtime(f), sec=round(len(y) / 16000, 2), **tone(y, female=c in FEMALE), voi=voiced(y))
            e = who(y); r["vec"] = [round(float(x), 4) for x in e]
            if refs and c in refs:
                if c not in rv: rv[c] = who(load(refs[c]))
                r["same"] = round(float(e @ rv[c]), 3)
            if hrt: r["emo"] = hrt(y)
            R[i] = r
    lack = [f for f in fs if "voi" not in R[name(f, d)]]          # 예전에 잰 것에는 울림이 없다
    for f in lack: R[name(f, d)]["voi"] = voiced(load(f))
    if todo or lack: json.dump(R, open(cf, "w"), ensure_ascii=False)
    return R


if __name__ == "__main__":
    refs = None; heart = "--emo" in sys.argv          # 감정은 match.py·traits.py가 더 잘 가른다. 느린 emotion2vec는 바랄 때만
    if heart: sys.argv.remove("--emo")
    if len(sys.argv) > 2 and sys.argv[-1].endswith(".json"):
        p = sys.argv.pop(); base = os.path.dirname(os.path.abspath(p))
        refs = {c: v["wav"] if os.path.exists(v["wav"]) else os.path.join(base, v["wav"]) for c, v in json.load(open(p)).items()}
    for d in sys.argv[1:]:
        R = ear(d, refs, heart)
        for i, r in sorted(R.items()):
            e = sorted(r.get("emo", {}).items(), key=lambda x: -x[1])[:2]
            print(f"{i:28s} {r['sec']:5.1f}초 {r['hz']:4d}Hz 폭 {r['span']:4.1f} 무게 {r['low']:5.1f} 맑음 {r['hnr']:4.1f} 울림 {r['voi']:.2f} 닮음 {r.get('same', 0):.2f} " + " ".join(f"{a} {b:.2f}" for a, b in e))
