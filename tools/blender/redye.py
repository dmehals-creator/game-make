"""빛깔만 바꾼 몸(12/31, M4-10): bake_body.py가 낸 새 몸(_new.json)의 정점 빛깔을 다른 표로 내보낸 몸에서 옮긴다. 다시 굽지 않는다.
python3 redye.py 이름_new.json 앞의_dump.json 바꾼_dump.json 나갈.json"""
import json
import sys

import numpy as np
from scipy.spatial import cKDTree

new, was, now = (json.load(open(p)) for p in sys.argv[1:4])
R = np.array(new["rest"]).reshape(-1, 3)
pat = np.array(new["pat"])
V, P = np.array(was["v"]), np.array(was["p"])
c0, c1 = np.array(was["c"]), np.array(now["c"])
assert c0.shape == c1.shape, (c0.shape, c1.shape)
c = np.array(new["c"]).reshape(-1, 4)
far = 0
for q in np.unique(np.round(pat, 2)):
    k = np.abs(pat - q) < 0.02
    m = np.abs(P - q) < 0.02
    if not m.any():
        m = np.ones(len(P), bool)
    # 빛깔까지 가까운 것: 겹쳐 입은 두 겉면이 섞이지 않게
    d, i = cKDTree(np.concatenate([V[m], c0[m][:, :3] * 0.25], 1)).query(np.concatenate([R[k], c[k][:, :3] * 0.25], 1))
    c[k] = c1[m][i]
    far = max(far, d.max())
new["c"] = [round(float(x), 5) for x in c.reshape(-1)]
json.dump(new, open(sys.argv[4], "w"))
print("옮김", len(c), "가장 먼 짝 %.3f" % far)
