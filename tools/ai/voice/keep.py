"""정한 본 목소리와 감정 본보기를 저장소에 남긴다: python keep.py 본목소리.json [본목소리.json …] → ../voice_refs/<인물>.ogg · <인물>_e.ogg(외침) · _s(슬픔) · _j(웃음) · _c(차분) 와 refs.json
나중에 대사를 더할 때 takes.py가 이 폴더의 refs.json을 그대로 읽는다. 여러 파일을 주면 뒤의 것이 앞의 것을 덮는다."""
import json, os, subprocess, sys
from common import HERE
from takes import refs

DST = os.path.join(HERE, "..", "voice_refs")


def save(wav, name):
    if os.path.abspath(wav) == os.path.abspath(os.path.join(DST, name)):
        return name  # 이미 남겨 둔 것(지금의 refs.json을 앞에 줄 때) — 다시 누르지 않는다
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-ac", "1", "-ar", "48000", "-c:a", "libvorbis", "-q:a", "3", os.path.join(DST, name)], check=True)
    return name


if __name__ == "__main__":
    out = {}
    for p in sys.argv[1:]:
        for c, v in refs(p).items():
            out[c] = {"wav": save(v["wav"], c + ".ogg"), "text": v["text"], "moods": {m: {"wav": save(q["wav"], f"{c}_{m}.ogg"), "text": q["text"]} for m, q in sorted(v["moods"].items())}}
    keep = {"refs.json"} | {v["wav"] for v in out.values()} | {q["wav"] for v in out.values() for q in v["moods"].values()}
    old = sorted(set(os.listdir(DST)) - keep)
    json.dump(dict(sorted(out.items())), open(os.path.join(DST, "refs.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("남긴 사람", len(out), "· 소리", len(keep) - 1, "· 이제 안 쓰는 옛 파일", old)
