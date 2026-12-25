"""목소리 도구가 함께 쓰는 것: 모델 자리, 대사 표, 소리 풀기 나누기"""
import ctypes, gc, importlib.util, os
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.environ.get('AI_MODELS', os.path.join(HERE, 'models'))   # q3vd · q3base · whisper · utmos 가 있는 폴더
THREADS = int(os.environ.get('NT', '4'))


def precise():
    """온 정밀도(float32)로 셈할 것인가. 반 정밀도(bf16)를 바로 셈하는 명령이 없는 CPU에서는 온 정밀도가 다섯 배쯤 빠르다(12/25에 잼).
    기억 공간은 두 배 든다. F32=0/1 로 억지로 정할 수 있다"""
    want = os.environ.get("F32", "")
    if want in ("0", "1"): return want == "1"
    try: info = open("/proc/cpuinfo").read()
    except OSError: return False
    return not any(f in info for f in ("amx_bf16", "avx512_bf16"))


def real():
    import torch
    return torch.float32 if precise() else torch.bfloat16


def voices():
    sp = importlib.util.spec_from_file_location('voices_src', os.path.join(HERE, '..', 'voices_src.py'))
    m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); return m


def syl(s):
    return sum(0xAC00 <= ord(c) <= 0xD7A3 for c in s)


def tokens(texts):
    """가장 긴 글의 음절 수로 잡은 넉넉한 길이(멈추지 않고 중얼거리는 것을 막는다)"""
    return int(max(syl(t) for t in texts) / 2.6 * 12.5) + 20


def qwen(name):
    """Qwen3-TTS를 CPU(bfloat16)로 연다. 소리로 푸는 일은 기억 공간을 많이 써서 셋씩 나누어 한다."""
    import torch
    from qwen_tts import Qwen3TTSModel
    torch.set_num_threads(THREADS)
    m = Qwen3TTSModel.from_pretrained(os.path.join(MODELS, name), device_map='cpu', dtype=real(), attn_implementation='sdpa')
    dec = m.model.speech_tokenizer.decode

    def split(items, *a, **k):
        if not isinstance(items, list): return dec(items, *a, **k)
        sr = None; res = [None] * len(items)
        order = sorted(range(len(items)), key=lambda i: items[i]['audio_codes'].shape[0])
        for q in range(0, len(order), 3):
            g = order[q:q + 3]; ws, sr = dec([items[i] for i in g], *a, **k)
            for i, x in zip(g, ws): res[i] = x
            gc.collect(); ctypes.CDLL('libc.so.6').malloc_trim(0)
        return res, sr
    m.model.speech_tokenizer.decode = split
    return m
