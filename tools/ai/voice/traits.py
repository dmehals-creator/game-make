"""목소리의 결을 재는 자: traits.py 폴더… → 폴더/traits.json (나이·거침·가슴 울림·위엄·긴장·연기 폭·감정)
Humaneness Ears Medium(LAION, CC BY 4.0)이 매긴 점수. 이 모델은 재는 데만 쓰고 게임에는 들어가지 않는다.
파일은 <인물>__<대사>.wav/ogg 또는 <인물>/<대사>.ogg"""
import glob, importlib.util, json, os, sys, warnings
warnings.filterwarnings("ignore")
import numpy as np, torch
from common import MODELS, THREADS

ROOT = f"{MODELS}/ears"
# 짧은 이름: (모델의 이름, 풀이)
VN = dict(age="vn_AGEV_reg", rough="vn_ROUG_reg", chest="vn_R_CHST_reg", throat="vn_R_THRT_reg", full="vn_FULL_reg", tense="vn_TENS_reg",
          auth="vn_S_AUTH_reg", drama="vn_S_DRAM_reg", rant="vn_S_RANT_reg", arouse="vn_AROU_reg", attack="vn_ATCK_reg", emph="vn_EMPH_reg",
          rng="vn_RANG_reg", vuln="vn_VULN_reg", volt="vn_VOLT_reg", valence="vn_VALN_reg", warm="vn_WARM_reg", news="vn_S_NEWS_reg", narr="vn_S_NARR_reg",
          conv="vn_S_CONV_reg", real="genuineness_0_6", harsh="eiv_extra:Soft_vs._Harsh", dom="eiv_extra:Submissive_vs._Dominant",
          mono="eiv_extra:Monotone_vs._Expressive", age2="eiv_extra:Age", enjoy="audiobox:CE", clean="audiobox:PQ")
EMO = ["Anger", "Sadness", "Distress", "Fear", "Pain", "Triumph", "Pride", "Amusement", "Elation", "Contempt", "Disappointment", "Bitterness", "Fatigue_Exhaustion", "Doubt",
       "Contemplation", "Hope_Enthusiasm_Optimism", "Impatience_and_Irritability", "Awe", "Astonishment_Surprise", "Relief", "Longing", "Teasing", "Malevolence_Malice"]


def predictor():
    # 이 모델은 transformers 5의 Whisper 층(값 하나를 돌려줌)에 맞춰 쓰였다. 4.x면 부르는 꼴을 맞춘다.
    from transformers.models.whisper.modeling_whisper import WhisperEncoderLayer as L
    import inspect
    if "layer_head_mask" in inspect.signature(L.forward).parameters:
        old = L.forward
        L.forward = lambda self, h, mask, *a, **k: (lambda r: r[0] if isinstance(r, tuple) else r)(old(self, h, mask, None))
    sys.path.insert(0, ROOT)
    spec = importlib.util.spec_from_file_location("ears_inference", f"{ROOT}/inference.py")
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m.Predictor(ROOT, "medium", "cpu", THREADS)


def files(d):
    return sorted(glob.glob(f"{d}/*.wav") + glob.glob(f"{d}/*.ogg") + glob.glob(f"{d}/*/*.ogg") + glob.glob(f"{d}/*/*.wav"))


def name(f, d):
    r = os.path.relpath(f, d); return os.path.splitext(r)[0].replace("/", "__")


if __name__ == "__main__":
    P = predictor()
    for d in sys.argv[1:]:
        out = json.load(open(f"{d}/traits.json")) if os.path.exists(f"{d}/traits.json") else {}
        for f in files(d):
            n = name(f, d)
            if n in out: continue
            r = P.predict(f)
            s, z = r["scores_raw"], r["scores_z"]
            out[n] = {k: round(s[v], 2) for k, v in VN.items()} | {"z": {k: round(z[v], 2) for k, v in VN.items() if z[v] is not None}, "emo": {e: round(s[f"emo_{e}"], 2) for e in EMO if f"emo_{e}" in s},
                 "cps": round(r["characters_per_second"], 1), "sec": round(r["duration_s"], 2), "bursts": [p["top3_classes"][0]["label"] for p in r["burst_event_proposals"]], "id": [round(x, 4) for x in r["orange_identity_250d"]]}
        json.dump(out, open(f"{d}/traits.json", "w"), ensure_ascii=False)
        print(d, len(out))
