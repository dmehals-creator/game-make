"""후보 가운데 본 목소리 고르기: pick.py 후보폴더 → 표와 후보폴더/picks.json (check.py를 먼저 돌린다)
점수 = 자연스러움 − 높낮이가 주문한 범위를 벗어난 만큼 − 목소리가 갑자기 튀는 만큼 − 틀리게 읽은 만큼"""
import json, os, sys
from common import voices
d, jobs = sys.argv[1], sys.argv[2:]; M = voices(); R = json.load(open(d + '/check.json'))
T = {j['id']: j['text'] for f in jobs for j in json.load(open(f))}; best = {}
for i, f in R.items():
    c = i.split('__')[0]
    if i not in T or c not in M.VOICE: continue
    lo, hi = M.VOICE[c][6]; p = f['f0'][1]; off = max(0, lo - p) / lo + max(0, p - hi) / hi
    s = f['mos'] - 6.0 * off - 0.8 * max(0.0, f['f0'][2] / max(1, p) - 1.75) - 0.35 * max(0, 3.2 - f['rate']) - 0.35 * max(0, f['rate'] - 7.5)
    s -= 6.0 * max(0.0, f.get('err', 0) - 0.03); best.setdefault(c, []).append((round(s, 2), i, off))
picks = {}
for c in M.V:
    r = sorted(best.get(c, []), reverse=True)
    if not r: print('✗', c, '후보 없음'); continue
    s, i, off = r[0]; ok = s >= 2.55 and off <= 0.12
    if ok: picks[c] = {'wav': f'{i}.wav', 'text': T[i], 'score': s}
    print('  ' if ok else '✗ ', c, M.VOICE[c][6], ' | '.join(f"{x}: {s:.2f} 자연 {R[x]['mos']} 높이 {R[x]['f0']} 틀림 {R[x].get('err')}" for s, x, _ in r[:3]))
json.dump(picks, open(d + '/picks.json', 'w'), ensure_ascii=False, indent=1)
