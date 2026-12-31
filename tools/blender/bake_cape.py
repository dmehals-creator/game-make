"""망토의 주름을 셈해 굽는다. 실행: python bake_cape.py assets/bodies/cape [그림 크기=1024]
나가는 것: cape.png — R · G = 가로 · 세로 기울기(0.5 = 평평, ±1.5) · B = 높이(0.5 = 0, ±60mm) · A = 그늘. 어느 장수든 함께 쓴다(cape.gdshader).
          cape_ink.png — 붓선과 농담(brushwork.py). 붓으로 칠하는 장수의 망토가 쓴다
"""
import os
import sys
import numpy as np
from scipy import ndimage as nd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cloth
import brushwork as bw

DST = sys.argv[1]
SIZE = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
LEN = 1.17                                             # cape.gd와 같은 값
wide = lambda v: 0.150 + (0.455 - 0.150) * v ** 0.80
rng = np.random.default_rng(4)


def soft(h, w, gh, gw, seed):
    g = np.random.default_rng(seed).random((gh + 3, gw + 3)) - 0.5
    return nd.zoom(g, ((h + 0.0) / (gh + 3), w / (gw + 3)), order=3)[:h, :w]


# 등에 걸친 천: 목두리에서 좁게 모였다가 아래로 퍼진다. 굵은 주름이 위에서 갈라져 내려오고, 등판에 걸려 비스듬한 당김도 생긴다
H, W = 64, 110
v = np.linspace(0, 1, H)[:, None].repeat(W, 1)
u = np.linspace(0, 1, W)[None, :].repeat(H, 0)
n1, n2, n3 = soft(H, W, 3, 6, 1), soft(H, W, 5, 12, 2), soft(H, W, 8, 20, 3)
ridge = lambda x: 2 * np.abs(np.sin(np.pi * x)) ** 0.72 - 1
split = np.clip((v - 0.25) / 0.5, 0, 1)
f = ridge(u * 6.2 + 1.5 * n1 + 0.35 * np.sin(u * 9 + 1) + 0.5 * n2 * v) * (0.80 + 0.9 * n1)
f += 0.55 * split * ridge(u * 13.3 + 2.2 * n1 + 0.8 * n2) * (0.6 + 1.6 * np.abs(n2))
f += 0.16 * ridge(u * 27 + 3 * n2)
deep = 0.009 + 0.026 * v ** 0.7
x = (u * 2 - 1) * wide(v)
back = -0.05 * np.sqrt(np.clip(1 - (x / 0.52) ** 2, 0.05, 1))
P = np.stack([x, -LEN * v, back - deep * f], -1)
pin = np.repeat(np.clip(1 - v / 0.03, 0, 1), 1, 1)
# 등과 어깨뼈: 천이 걸리는 둥근 몸
a = np.linspace(0, np.pi * 2, 33)
by = np.linspace(-0.02, -LEN * 0.95, 20)
br = np.interp(-by, [0, 0.12, 0.35, 0.55, 0.9, 1.2], [0.13, 0.21, 0.20, 0.19, 0.24, 0.24])
B = np.stack([np.cos(a)[None] * br[:, None] * 1.15, by[:, None].repeat(33, 1), 0.155 + np.sin(a)[None] * br[:, None]], -1)
fl = (B.reshape(-1, 3), [(y * 33 + i, y * 33 + i + 1, y * 33 + 34 + i, y * 33 + 33 + i) for y in range(19) for i in range(32)])
rest = P * [1.01, 1.005, 1.0]
Q = cloth.run({"망토": dict(P=P, closed=False, rest=rest, pin=pin, floor_mesh=[fl], gravity=(0.15, -9.8, 0.6), frames=22, seed=2, kick=0.0, stiff=10.0, bend=10.0, keep=0.005)}, sys.argv[3] if len(sys.argv) > 3 else "/tmp/cloth")["망토"]

# 천의 제자리(가닥, 길이)마다 등에서 뜬 높이
gx, gy = np.meshgrid(np.linspace(0, 1, 512), np.linspace(0, 1, 512))
h = nd.map_coordinates(-Q[..., 2], [gy * (H - 1), gx * (W - 1)], order=3, mode="nearest")
h = nd.gaussian_filter(h, 3.0)
base = np.stack([nd.gaussian_filter1d(nd.gaussian_filter1d(h, 85, axis=1, mode="nearest"), 30, axis=0, mode="nearest")])[0]
h = h - base
# 위는 목두리에 물려 얕게
h *= np.clip(gy / 0.06, 0.25, 1)
h = 0.036 * np.tanh(h / 0.036)
h = nd.zoom(h, SIZE / 512, order=3)
gy = np.linspace(0, 1, SIZE)[:, None]
gx = np.linspace(0, 1, SIZE)[None]
# 잔 구김과 올: 밑단으로 갈수록 해지고 구겨짐
f1 = soft(SIZE, SIZE, 60, 46, 7) * 0.0016 + soft(SIZE, SIZE, 150, 110, 8) * 0.0006
h = h + f1 * (0.5 + 0.8 * gy)
du = np.gradient(h, axis=1) * SIZE / (2 * wide(gy))
dv = np.gradient(h, axis=0) * SIZE / LEN
ao = np.ones_like(h)
for r, k in ((14, 0.008), (40, 0.018)):
    ao *= 1 - 0.55 * np.clip(-(h - nd.gaussian_filter(h, r, mode="nearest")) / k, 0, 1)
img = np.stack([0.5 + du / 3, 0.5 + dv / 3, 0.5 + h / 0.120, ao], -1)
print("높이 %.0f ~ %.0f mm · 기울기 %.2f" % (h.min() * 1000, h.max() * 1000, np.percentile(np.abs(du), 95)))
from PIL import Image
os.makedirs(os.path.dirname(DST) or ".", exist_ok=True)
Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(DST + ".png")

# 붓선은 진짜 길이로 편 천에서 긋고(위가 좁고 아래가 넓다) 그림의 자리로 되돌린다
PXM = 900
hh, ww = int(LEN * PXM), int(2 * wide(1.0) * PXM)
my = np.linspace(0, 1, hh)[:, None].repeat(ww, 1)
mx = np.linspace(-wide(1.0), wide(1.0), ww)[None].repeat(hh, 0)
flat = nd.map_coordinates(h, [my * (SIZE - 1), (mx / (2 * wide(my)) + 0.5) * (SIZE - 1)], order=1, mode="nearest")
F = np.stack([mx, -my * LEN, flat], -1)
main, fine, dens, keep = bw.cloth(F, np.array([0.0, 0.0, 1.0])[None, None].repeat(hh, 0).repeat(ww, 1), PXM, False, 77, 3.2)
back = lambda a: nd.map_coordinates(a, [gy.repeat(SIZE, 1) * (hh - 1), ((gx.repeat(SIZE, 0) - 0.5) * 2 * wide(gy) / (2 * wide(1.0)) + 0.5) * (ww - 1)], order=1, mode="nearest")
Image.fromarray((bw.pack(*(back(a) for a in (main, fine, dens, keep))) * 255 + 0.5).astype(np.uint8)).save(DST + "_ink.png")
