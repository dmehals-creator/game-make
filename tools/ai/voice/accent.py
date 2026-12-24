"""우리말로 또렷하게 들리는지 잰다: accent.py 폴더 [이름조각,…] → 폴더/accent.json, 표
받아쓰기 모델(Whisper)에게 '이 소리가 이 우리말 글이다'가 얼마나 그럴듯한지 물어 글자마다의 로그 확률 평균을 낸다(0에 가까울수록 또렷한 우리말).
외국어로 적은 연기 지시가 억양을 흐리는지 견주려고 만들었다(12/24)."""
import glob, json, os, sys, warnings
warnings.filterwarnings('ignore')
import librosa, numpy as np, soundfile as sf, torch
from common import MODELS, THREADS
torch.set_num_threads(THREADS)
d = sys.argv[1].rstrip('/'); want = sys.argv[2].split(',') if len(sys.argv) > 2 else None
T = {j['id']: j['text'] for j in json.load(open(d + '.json'))}; cf = d + '/accent.json'
R = json.load(open(cf)) if os.path.exists(cf) else {}
ids = [i for i in T if os.path.exists(f'{d}/{i}.wav') and i not in R and (not want or any(w in i for w in want))]
if ids:
    from transformers import WhisperForConditionalGeneration, WhisperProcessor
    pr = WhisperProcessor.from_pretrained(f'{MODELS}/whisper'); tk = pr.tokenizer
    w = WhisperForConditionalGeneration.from_pretrained(f'{MODELS}/whisper', dtype=torch.bfloat16).eval()
    pre = tk.convert_tokens_to_ids(['<|startoftranscript|>', '<|ko|>', '<|transcribe|>', '<|notimestamps|>'])
    for i in ids:
        y, sr = sf.read(f'{d}/{i}.wav'); y = (y if y.ndim == 1 else y.mean(1)).astype(np.float32)
        y = librosa.resample(y, orig_sr=sr, target_sr=16000); y = y / max(1e-3, np.abs(y).max()) * 0.6
        t = tk.encode(' ' + T[i], add_special_tokens=False); ids_ = torch.tensor([pre + t])
        with torch.inference_mode():
            lg = w(input_features=pr(y, sampling_rate=16000, return_tensors='pt').input_features.to(torch.bfloat16), decoder_input_ids=ids_).logits.float().log_softmax(-1)
        p = lg[0, len(pre) - 1:-1].gather(1, torch.tensor(t)[:, None])[:, 0]
        # 말줄임·쉼표·느낌표는 적는 사람 마음이므로 글자가 든 조각만 본다
        k = [n for n, x in enumerate(t) if any('가' <= c <= '힣' or c == '\ufffd' for c in tk.decode([x]))]
        R[i] = round(float(p[k].mean()), 3); json.dump(R, open(cf, 'w'), ensure_ascii=False, indent=0)
for i in sorted(R): print(f'{i:40s}{R[i]:7.2f}')
