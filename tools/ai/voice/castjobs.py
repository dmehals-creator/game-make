"""목소리 후보 주문을 만든다: castjobs.py 나갈.json 후보수 [tag=이름] [인물...]
한 사람당 대표 대사 + 한 줄 더(본 목소리로 쓸 만큼 길게). 느낌표는 마침표로 바꾼다(외치면 목소리가 높고 갈라진다)."""
import json, sys
from common import voices, syl
m = voices(); out, n, who = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
tag = who.pop(0)[4:] if who and who[0].startswith('tag=') else ''
SKIP = {'fall', 'refuse', 'betray', 'news_bad', 'news', 'b_low', 'b_lose', 'b_volley', 'b_flags'}
jobs = []
for c, (sig, l) in m.V.items():
    if who and c not in who: continue
    t = l[sig]; a = syl(t); cand = [k for k in l if k not in SKIP | {sig}]
    if a < 22 and cand:
        k = min(cand, key=lambda k: abs(a + syl(l[k]) - 28)); t = t + ' ' + l[k]
    for i in range(n): jobs.append(dict(id=f'{c}__{tag}{i}', seed=0, desc=m.instruct(c), text=t.replace('!', '.')))
jobs.sort(key=lambda j: syl(j['text']))
json.dump(jobs, open(out, 'w'), ensure_ascii=False, indent=1); print(len(jobs), '건')
