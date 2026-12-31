"""영웅의 몸을 블렌더(bpy)로 촘촘히 빚어 굴곡(법선) · 그늘 · 닳은 자국을 굽는다. 게임에는 결과만 들어간다.
실행: python bake_body.py 폴더/hanxin.json assets/bodies/hanxin [그림 크기=2048]
- 들어오는 것: dump_body.gd가 내보낸 겉면마다의 격자. 나가는 것: *_nrm.png(법선 RG) · *_mix.png(R 그늘 · G 밝기 · B 닳음 · A 끈과 금실) · *_ink.png(붓선과 농담, brushwork.py) · *.json(새 몸 → pack_body.gd가 .res로)
- 옷(무늬 21 · 38): 천을 넉넉히 잡아(rest) 떨어뜨려 주름을 셈함. 갑옷(24 · 23)과 테두리(25)는 조각마다 높이를 빚음.
"""
import json
import sys
import numpy as np
from scipy import ndimage as nd
import bpy
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cloth
import brushwork as bw

SRC, DST = sys.argv[1], sys.argv[2]
SIZE = int(sys.argv[3]) if len(sys.argv) > 3 else 2048
RNG = np.random.default_rng(7)

d = json.load(open(SRC))
V, N, C, UV, PAT = (np.array(d[k], float) for k in ("v", "n", "c", "uv", "p"))
BI = np.array(d["b"], int).reshape(-1, 4)
BW = np.array(d["w"], float).reshape(-1, 4)
TRI = np.array(d["i"], int).reshape(-1, 3)
NB = BI.max() + 1


# ------------------------------------------------------------------ 격자
def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def smooth_step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cubic(a, x, wrap):
    """a의 0번 축을 x(실수 번호)에서 부드럽게 뽑는다"""
    n = a.shape[0] - 1
    i = np.clip(np.floor(x).astype(int), 0, n - 1)
    t = (x - i).reshape((-1,) + (1,) * (a.ndim - 1))
    ix = (lambda k: np.mod(k, n)) if wrap else (lambda k: np.clip(k, 0, n))
    p0, p1, p2, p3 = a[ix(i - 1)], a[ix(i)], a[ix(i + 1)], a[ix(i + 2)]
    return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t**2 + (3 * p1 - p0 - 3 * p2 + p3) * t**3)


def linear(a, x):
    n = a.shape[0] - 1
    i = np.clip(np.floor(x).astype(int), 0, n - 1)
    t = (x - i).reshape((-1,) + (1,) * (a.ndim - 1))
    return a[i] * (1 - t) + a[i + 1] * t


def lift(a, h, w, closed, soft=True):
    """(nr, row, …) → (h, w, …)"""
    r = np.linspace(0, a.shape[0] - 1, h)
    s = np.linspace(0, a.shape[1] - 1, w)
    if not soft:
        return np.moveaxis(linear(np.moveaxis(linear(a, r), 1, 0), s), 0, 1)
    b = cubic(a, r, False) if a.shape[0] > 4 else linear(a, r)      # 고리가 적은 띠는 모서리를 살린다
    return np.moveaxis(cubic(np.moveaxis(b, 1, 0), s, closed), 0, 1)


def grads(P, closed):
    if closed:
        q = np.concatenate([P[:, -2:-1], P, P[:, 1:2]], 1)
        ds = (q[:, 2:] - q[:, :-2]) * 0.5
    else:
        ds = np.gradient(P, axis=1)
    return ds, np.gradient(P, axis=0) if P.shape[0] > 1 else P * 0


def normals(P, closed, ref):
    ds, dr = grads(P, closed)
    n = np.cross(ds, dr)
    bad = np.linalg.norm(n, axis=-1) < 1e-12
    n = unit(n)
    n[bad] = ref[bad]
    sign = np.sign(np.sum(n * ref))
    return n * (sign if sign != 0 else 1.0)


def blur(a, sr, ss, closed):
    if sr > 0:
        a = nd.gaussian_filter1d(a, sr, axis=0, mode="nearest")
    if ss > 0:
        if closed:
            b = nd.gaussian_filter1d(a[:, :-1], ss, axis=1, mode="wrap")
            return np.concatenate([b, b[:, :1]], 1)
        a = nd.gaussian_filter1d(a, ss, axis=1, mode="nearest")
    return a


def noise(h, w, cell, closed, seed=0, oct=3):
    out = np.zeros((h, w))
    amp = 1.0
    r = np.random.default_rng(seed)
    for _ in range(oct):
        gh, gw = max(2, int(round(h / cell))), max(3, int(round(w / cell)))
        g = r.random((gh + 1, gw + 1))
        if closed:
            g[:, -1] = g[:, 0]
        out += amp * (lift(g[..., None], h, w, closed)[..., 0] if gh >= 4 else lift(g[..., None], h, w, closed, False)[..., 0])
        amp *= 0.5
        cell = max(1.0, cell * 0.5)
    return out / (2 - amp * 2)


def beast(h, w):
    """짐승 얼굴의 높이(0~1쯤)와 골의 짙기. 가로 -1~1, 세로 -1(이마) ~ 1(턱). 은 · 주나라 청동 그릇의 짐승무늬에서"""
    v, u = np.mgrid[0:h, 0:w]
    u, v = np.abs(u / (w - 1) * 2 - 1), v / (h - 1) * 2 - 1
    dome = lambda x, y, rx, ry, p=0.5: np.clip(1 - ((u - x) / rx) ** 2 - ((v - y) / ry) ** 2, 0, 1) ** p

    def stroke(pts, r0, r1):
        best = np.zeros(u.shape)
        m = len(pts) - 1
        for i in range(m):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            L = (x1 - x0) ** 2 + (y1 - y0) ** 2 + 1e-9
            k = np.clip(((u - x0) * (x1 - x0) + (v - y0) * (y1 - y0)) / L, 0, 1)
            r = r0 + (r1 - r0) * (i + k) / m
            best = np.maximum(best, np.sqrt(np.clip(1 - ((u - x0 - k * (x1 - x0)) ** 2 + (v - y0 - k * (y1 - y0)) ** 2) / r**2, 0, 1)))
        return best

    def curl(cx, cy, r, turn, start, way=1):
        a = np.linspace(0, turn * 2 * np.pi, 26)
        k = 1 - 0.82 * a / a[-1]
        return [(cx + r * q * np.cos(start + way * b), cy + r * q * np.sin(start + way * b)) for b, q in zip(a, k)]

    H = 0.18 + 0.30 * dome(0, 0.0, 1.15, 1.15)
    add = lambda k, m: np.maximum(H, m * k + H * (1 - 0.45 * m))
    H = add(0.80, stroke([(0.0, -0.62), (0.03, -0.20), (0.05, 0.16)], 0.10, 0.17))                         # 콧등
    H = add(0.95, dome(0.0, 0.20, 0.24, 0.17))                                                                    # 코
    H = add(0.78, dome(0.24, 0.40, 0.27, 0.17))                                                                   # 윗입술
    H = add(0.62, dome(0.62, 0.22, 0.24, 0.22))                                                                   # 볼
    H = add(1.00, stroke([(0.10, -0.16), (0.30, -0.36), (0.54, -0.42)] + curl(0.66, -0.36, 0.17, 1.15, -2.4), 0.115, 0.045))      # 눈썹이 말려 올라간 뿔
    H = add(0.72, stroke([(0.0, -0.70), (0.16, -0.62)] + curl(0.27, -0.70, 0.13, 1.1, 2.4, -1), 0.075, 0.035))                         # 이마의 구름
    H = add(0.70, stroke([(0.66, 0.02)] + curl(0.82, 0.02, 0.15, 1.1, 3.1), 0.070, 0.035))                       # 갈기
    H = add(0.66, stroke([(0.52, 0.52)] + curl(0.66, 0.52, 0.15, 1.1, 3.1, -1), 0.070, 0.035))
    socket = dome(0.36, -0.08, 0.235, 0.165, 1.0)
    H = H - 0.42 * smooth_step(0.0, 0.35, socket)
    H = np.maximum(H, 0.92 * dome(0.36, -0.07, 0.165, 0.120) * (dome(0.36, -0.07, 0.165, 0.120) > 0.05))      # 부릅뜬 눈
    H = H - 0.38 * smooth_step(0.0, 0.5, dome(0.34, -0.07, 0.055, 0.050, 1.0))                                 # 눈동자
    H = H - 0.35 * smooth_step(0.0, 0.5, dome(0.105, 0.235, 0.055, 0.045, 1.0))                               # 콧구멍
    mouth = dome(0.0, 0.62, 0.50, 0.115, 1.0)
    H = H - 0.50 * smooth_step(0.0, 0.3, mouth)
    H = np.maximum(H, 0.80 * stroke([(0.27, 0.50), (0.25, 0.78)], 0.070, 0.015))                               # 송곳니
    H = np.maximum(H, 0.60 * stroke([(0.09, 0.53), (0.09, 0.64)], 0.050, 0.035))
    H = add(0.62, dome(0.0, 0.88, 0.34, 0.13))
    edge = np.minimum(1 - u, 1 - np.abs(v))
    H = np.where(edge < 0.075, 0.50 + 0.20 * np.sin(np.clip(edge / 0.075, 0, 1) * np.pi), H)                  # 테
    H = nd.gaussian_filter(H, w / 260)
    return H, np.clip((nd.gaussian_filter(H, w / 22) - H) * 2.6, 0, 1)


class Part:
    def __init__(s, k, e):
        s.k = k
        s.at, s.nr, s.row, s.closed, s.kind = e
        s.n = s.nr * s.row
        s.closed = bool(s.closed)
        g = lambda a: a[s.at:s.at + s.n].reshape(s.nr, s.row, -1)
        s.P, s.N, s.C, s.UV = g(V), g(N), g(C), g(UV)
        s.pat = int(PAT[s.at] + 0.01)
        w = np.zeros((s.n, NB))
        for q in range(4):
            np.add.at(w, (np.arange(s.n), BI[s.at:s.at + s.n, q]), BW[s.at:s.at + s.n, q])
        s.W = w.reshape(s.nr, s.row, NB)
        a = np.linalg.norm(np.diff(s.P, axis=1), axis=-1).sum(1)
        b = np.linalg.norm(np.diff(s.P, axis=0), axis=-1).sum(0)
        s.wide, s.long = float(a.max()), float(np.median(b))
        s.moved = None      # 천을 셈한 자리(촘촘한 격자)
        s.low = (s.nr, s.row)


parts = [Part(k, e) for k, e in enumerate(d["parts"])]


# ------------------------------------------------------------------ 천을 떨어뜨리기(cloth.py)
JOBS = {}


def tube(P):
    h, w = P.shape[:2]
    return P.reshape(-1, 3), [(y * w + x, y * w + x + 1, y * w + w + x + 1, y * w + w + x) for y in range(h - 1) for x in range(w - 1)]


def ends(h, a, b):
    e = np.zeros(h)
    e[:a] = 1
    if b:
        e[-b:] = 1
    return e


def ridge(x):
    """둥근 등과 좁은 골(-1~1)"""
    return 2 * np.abs(np.sin(np.pi * x)) ** 0.75 - 1


def crumple(pt, step, amp, folds, g, inner=0.86, a=2, b=2, hold=0.0, **kw):
    """큰 주름의 길을 먼저 잡고(folds(v, u, n1, n2) → 주름의 번호, amp(v) → 깊이) 천을 놓아 가라앉힌다"""
    h, w = max(10, int(pt.long / step)), max(16, int(pt.wide / step))
    P = lift(pt.P, h, w, pt.closed)
    N0 = normals(P, pt.closed, lift(pt.N, h, w, pt.closed))
    v = np.linspace(0, 1, h)[:, None].repeat(w, 1)
    u = np.linspace(0, 1, w)[None, :].repeat(h, 0)
    sd = kw.get("seed", 1)
    n1 = noise(h, w, 0.10 / step, pt.closed, sd + 1, 2) - 0.5
    n2 = noise(h, w, 0.05 / step, pt.closed, sd + 2, 2) - 0.5
    f = ridge(folds(v, u, n1, n2)) * (0.75 + 0.9 * n1)
    F = P + N0 * (amp(v) * (f + 0.35))[..., None]
    pin = np.maximum(np.repeat(ends(h, a, b)[:, None], w, 1), hold)          # hold: 제자리로 돌아오려는 약한 힘(품이 꺼지지 않게)
    c = P[:, :-1].mean(1, keepdims=True)
    inn = lift(pt.P, max(6, h // 3), 33, pt.closed)
    ci = inn[:, :-1].mean(1, keepdims=True)
    JOBS[pt.k] = dict(P=F, closed=pt.closed, rest=c + (F - c) * 1.03, pin=pin, floor_mesh=[] if hold else [tube(ci + (inn - ci) * inner)], gravity=g, **kw)


def of(pat, lo=0):
    return [p for p in parts if p.pat == pat and p.nr * p.row > lo]


hump = lambda v, a, b: smooth_step(0, a, v) * smooth_step(0, b, 1 - v)
for p in parts:
    x = p.P[..., 0].mean()
    y = p.P[..., 1]
    if p.pat == 21 and p.nr >= 20 and abs(x) > 0.2:                      # 소매: 팔을 내리면 손 쪽이 아래. 팔꿈치와 손목 위에 겹겹이 모인다
        crumple(p, 0.010, lambda v: 0.0085 * hump(v, 0.25, 0.10) * (0.55 + 0.75 * np.exp(-((v - 0.80) / 0.16) ** 2)),
                lambda v, u, n1, n2: v * 7.5 + 1.3 * np.sin(2 * np.pi * u + 0.6) * (1 - 0.4 * v) + 1.6 * n1 + 0.5 * n2,
                (2.0 * np.sign(x), 0, -0.6), 0.80, hold=0.07, seed=3 if x > 0 else 5, frames=20, bend=6.0, stiff=6.0, kick=0.0)
        p.low = (40, 33)
    elif p.pat == 38 and p.nr == 5:                                       # 허리의 비단 띠: 가로로 접힌 주름
        crumple(p, 0.007, lambda v: 0.0045 * hump(v, 0.2, 0.2),
                lambda v, u, n1, n2: v * 4.2 + 0.7 * np.sin(2 * np.pi * u * 2) + 1.5 * n1, (0, -0.5, 0), 0.97, hold=0.25, seed=11, frames=12, keep=0.002, bend=3.0, kick=0.0)
        p.low = (13, 65)
    elif p.pat == 21 and p.nr == 37:                                      # 망토의 목두리: 길게 말린 주름
        crumple(p, 0.008, lambda v: 0.0058 * hump(v, 0.12, 0.12),
                lambda v, u, n1, n2: u * 3 + 0.55 * np.sin(2 * np.pi * v * 1.5 + p.k) + 1.1 * n1 + 0.4 * n2, (0, -0.6, 0), 0.93, hold=0.2, seed=13 + p.k, frames=14, keep=0.002, bend=4.0, kick=0.0)
        p.low = (57, 21)

sk = [p for p in parts if p.pat == 21 and p.nr == 11 and p.row == 41]
if sk:
    # 옷자락과 밑단은 한 장으로 떨어뜨린다: 굵기가 저마다 다른 주름이 아래로 갈수록 깊어지고 둘씩 모인다
    top, hem = sk[0], parts[sk[0].k + 1]
    P = np.concatenate([top.P, hem.P[1:]], 0)
    hh, ww = 50, 161
    cen = lambda a: a[:, :-1].mean(1, keepdims=True)
    # 본디 있던 잔 물결은 펴고 새 주름을 잡는다
    G = blur(lift(P, hh, ww, True), 1, 5, True)
    v = np.linspace(0, 1, hh)[:, None].repeat(ww, 1)
    u = np.linspace(0, 1, ww)[None, :].repeat(hh, 0)
    n1 = noise(hh, ww, 26, True, 31, 2) - 0.5
    n2 = noise(hh, ww, 12, True, 33, 2) - 0.5
    f = ridge(u * 14 + 1.5 * np.sin(2 * np.pi * u * 2 + 0.9) + 0.8 * np.sin(2 * np.pi * u * 3) + 1.3 * n1 * v)
    f = f * (0.70 + 1.3 * n1) + 0.10 * ridge(u * 41 + 2.0 * n2)
    Gn = normals(G, True, lift(np.concatenate([top.N, hem.N[1:]], 0), hh, ww, True))
    Gn[..., 1] = 0
    Gn = unit(Gn)
    F = G + Gn * ((0.004 + 0.021 * v ** 1.1) * smooth_step(0.03, 0.3, v) * (f + 0.05))[..., None]
    pin = np.maximum(1 - smooth_step(0.10, 0.20, v), 0.10)
    c = cen(F)
    JOBS[top.k] = dict(P=F, closed=True, rest=c + (F - c) * 1.03, pin=pin, floor_mesh=[], gravity=(0, -2.5, 0), frames=18, seed=21, kick=0.0, stiff=8.0, bend=6.0, keep=0.004)
DONE = cloth.run(JOBS, os.path.join(os.path.dirname(SRC), "cloth"))
for k, q in DONE.items():
    parts[k].moved = q
if sk:
    M = DONE[top.k]
    ww = M.shape[1]
    hh = M.shape[0]
    cut = int(round((top.nr - 1) / (P.shape[0] - 1) * (hh - 1)))
    top.moved, hem.moved = M[:cut + 1], M[cut:]
    top.low, hem.low = (22, 113), (4, 113)
    under = [p for p in parts if p.pat == 21 and p.nr == 3 and p.row == 41][0]
    b = lift(under.P, 30, ww, True)
    shift = (M[-8:] - G[-8:]).mean(0, keepdims=True)
    shift[..., 1] = 0
    k = np.linspace(0, 1, 30)[:, None, None]
    under.moved = b + shift * (0.6 + 0.30 * k) - unit(b - cen(b)) * 0.009
    under.low = (4, 113)
for p in parts:
    if p.pat in (24, 23) and p.nr > 15:
        p.low = (p.nr, 49)
    elif p.pat in (24, 23, 25) and not p.closed:
        p.low = (p.nr, 25)
for p in parts:
    if p.kind == "beast":
        # 짐승 얼굴: 굵은 굴곡은 몸의 겉에, 잔 굴곡은 그림에
        H, D = beast(150, 180)
        q = lift(p.P, 150, 180, False)
        n = normals(q, False, lift(p.N, 150, 180, False))
        side = smooth_step(0.0, 0.05, np.minimum(np.linspace(0, 1, 180), 1 - np.linspace(0, 1, 180)))[None, :] * smooth_step(0.0, 0.05, np.minimum(np.linspace(0, 1, 150), 1 - np.linspace(0, 1, 150)))[:, None]
        p.moved = q + n * (H * side * p.wide * 0.105)[..., None]
        p.dark = lambda h, w, D=D: np.clip(nd.zoom(D, (h / 150, w / 180), order=1)[:h, :w], 0, 1)
        p.low = (25, 31)
    elif p.kind == "studs":
        p.low = (p.nr, p.row)
print("천 셈 끝", flush=True)
for p in parts:
    if p.moved is not None:
        rad = lambda a: np.linalg.norm(a - a[:, :-1].mean(1, keepdims=True), axis=-1).mean()
        print("  %d 품 %.3f → %.3f" % (p.k, rad(lift(p.P, *p.moved.shape[:2], p.closed)), rad(p.moved)))
if "--sims" in sys.argv:
    # 주름만 살펴본다
    from PIL import Image
    y, sheet = 0, np.zeros((1400, 1500))
    for p in parts:
        if p.moved is not None and p.k not in (11, 7, 55):
            Q = lift(p.moved, int(p.long * 700), int(p.wide * 700), p.closed)
            n = normals(Q, p.closed, lift(p.N, *Q.shape[:2], p.closed))
            b = normals(blur(Q, 60, 60, p.closed), p.closed, lift(p.N, *Q.shape[:2], p.closed))
            s = 0.5 + 0.5 * (n * unit(b + 0.7 * np.cross(b, [0, 1, 0]) + [0, 0.5, 0])).sum(-1)
            sheet[y:y + s.shape[0], :s.shape[1]] = s[:, :1500][:1400 - y]
            y += s.shape[0] + 8
    Image.fromarray((np.clip(sheet[:y], 0, 1) * 255).astype(np.uint8)).save(DST + "_sims.png")
    sys.exit()


# ------------------------------------------------------------------ 그림에 앉히기(겉면마다 네모 한 칸)
PAD = 5


def pack(dens):
    boxes = []
    for p in parts:
        # 천을 구긴 겉면은 제 길이가 늘어난 만큼 넉넉히
        w = max(12, int(p.wide * dens * p.scale))
        h = max(12, int(p.long * dens * p.scale))
        turn = h > w
        boxes.append((p, h, w, turn))
    x = y = tall = 0
    for p, h, w, turn in sorted(boxes, key=lambda b: -min(b[1], b[2])):
        bw, bh = (h, w) if turn else (w, h)
        bw += PAD * 2
        bh += PAD * 2
        if bw > SIZE:
            return False
        if x + bw > SIZE:
            x, y, tall = 0, y + tall, 0
        if y + bh > SIZE:
            return False
        p.box = (x + PAD, y + PAD, w, h, turn)
        x += bw
        tall = max(tall, bh)
    return True


for p in parts:
    p.scale = {"beast": 1.9 if p.wide > 0.12 else 4.6, "studs": 2.0, "dragon": 4.5, "gilt": 3.0}.get(p.kind, 0.0) or 0.55 if p.k in (0, 1, 2, 3) or (p.pat == 21 and p.nr == 4 and p.row == 27) else 1.0
lo, hi = 200.0, 3000.0
for _ in range(20):
    mid = (lo + hi) / 2
    if pack(mid):
        lo = mid
    else:
        hi = mid
pack(lo)
print("1미터에 점 %d개" % lo, flush=True)


# ------------------------------------------------------------------ 겉면마다 빚기
def scale_cells(u, v, seed):
    """비늘 한 장 한 장: 높이(미터) · 밝기 · 닳음 · 끈. 윗줄이 아랫줄을 덮는다"""
    row = np.floor(v)
    out = np.full(u.shape, -1.0)
    tone = np.ones(u.shape)
    wear = np.zeros(u.shape)
    lace = np.zeros(u.shape)
    r = np.random.default_rng(seed)
    T = r.random((128, 128, 6))
    cols = int(round(u.max() - u.min()))
    for up in (1, 0):                       # 아랫줄 먼저, 윗줄을 그 위에
        rw = row + up
        t = v - rw + 0.0                    # 이 줄의 위 끝에서 잰 길이(0~1, 아랫줄은 음수)
        x = u + 0.5 * np.mod(rw, 2)
        cx = np.floor(x)
        dx = (x - cx - 0.5) * 2
        q = T[(rw.astype(int)) % 128, (cx.astype(int) % max(cols, 1)) % 128]
        dx = dx + (q[..., 0] - 0.5) * 0.05
        low = 0.50 + 0.46 * (1 - np.clip(np.abs(dx), 0, 1) ** 2.6) ** (1 / 2.6) + (q[..., 1] - 0.5) * 0.05
        e = np.minimum(low - t, (1.0 - np.abs(dx)) * 0.62)          # 가장자리까지(줄 높이 단위)
        ins = e > 0
        bev = smooth_step(0.0, 0.075, e)
        h = 0.0030 * (t + 1) + 0.0028 * (1 - dx**2) + (q[..., 2] - 0.5) * 0.0018 * dx * 1.2 + (q[..., 3] - 0.5) * 0.0016 * t
        h = h + 0.0016 * bev
        h = np.where(ins, h, -1)
        take = h > out
        out = np.where(take, h, out)
        tone = np.where(take, 0.80 + 0.42 * q[..., 4], tone)
        # 닳은 자국: 아래 모서리와 볼록한 가운데
        ed = np.exp(-((e - 0.055) / 0.035) ** 2) * smooth_step(0.25, 0.75, t) * (0.35 + 0.9 * q[..., 5])
        wear = np.where(take, ed, wear)
        # 엮은 끈: 윗줄 밑에서 나온 두 가닥이 가운데로 모인다(V)
        z = np.abs(np.abs(dx) - 0.40 * (0.62 - t) / 0.62 - 0.05)
        c = (1 - smooth_step(0.055, 0.105, z)) * smooth_step(-0.7, -0.5, t) * (1 - smooth_step(0.50, 0.56, t))
        lace = np.where(take, c, lace)
        out = out + np.where(take, c * 0.0012, 0)
        SCALE["e"], SCALE["t"], SCALE["q"] = (np.where(take, a, SCALE.get(k, b)) if up == 0 else np.where(take, a, b) for k, a, b in (("e", np.abs(e), 0 * e), ("t", np.clip(t, 0, 1), 0 * e), ("q", q[..., 4], 0 * e)))
    gap = out < 0
    out[gap] = 0.0008
    tone[gap] = 0.35
    return out, tone, wear, lace


def plate_cells(u, v, cw, ch, seed, solid):
    """세워 엮은 긴 쇳조각(항우): 옆으로 조금씩 포개고, 줄마다 둥근 쇠띠와 못으로 묶는다. solid = 통쇠로 된 목 둘레(0~1)"""
    row, cx = np.floor(v).astype(int), np.floor(u).astype(int)
    t, dx = v - row, (u - cx - 0.5) * 2
    cols = max(int(round(u.max() - u.min())), 1)
    q = np.random.default_rng(seed).random((128, 128, 6))[row % 128, (cx % cols) % 128]
    ax, bot = (1 - np.abs(dx)) * 0.5 * cw, (1 - t) * ch
    rr = 0.009                                                                # 둥근 아래 모서리
    e = np.where((ax < rr) & (bot < rr), rr - np.hypot(rr - ax, rr - bot), np.minimum(ax, bot))
    bev = smooth_step(0.0, 0.0026, e)
    h = (0.0022 + 0.0016 * dx + 0.0024 * (1 - dx**2) + 0.0016 * t + (q[..., 0] - 0.5) * 0.0022 * dx + (q[..., 1] - 0.5) * 0.0020 * t) * bev
    tone = (0.78 + 0.44 * q[..., 2]) * (0.35 + 0.65 * bev)
    wear = np.exp(-((e - 0.0024) / 0.0014) ** 2) * (0.35 + 0.8 * q[..., 3])
    # 쇠띠: 줄이 만나는 자리
    y = np.minimum(t, 1 - t + 0.0) * ch
    y = np.where(t < 0.5, t * ch - 0.0045, 1.0)
    s = np.clip(1 - (y / 0.0052) ** 2, 0, 1)
    band = s > 0
    h = np.where(band, 0.0040 + 0.0042 * np.sqrt(s), h)
    tone = np.where(band, 0.70 + 0.55 * s, tone)
    wear = np.where(band, smooth_step(0.72, 1.0, s) * 0.75, wear)
    # 못: 조각이 맞닿는 자리마다 쇠띠 바로 아래
    d = np.hypot(ax, t * ch - 0.0155) / 0.0047
    k = np.sqrt(np.clip(1 - d**2, 0, 1))
    h = np.where(d < 1, 0.0040 + 0.0032 * k, h)
    tone = np.where(d < 1, 0.8 + 0.5 * k, np.where(d < 1.35, tone * 0.6, tone))
    wear = np.where(d < 1, smooth_step(0.55, 0.95, k) * 0.9, wear)
    # 붉은 끈: 조각마다 아래쪽에 두 땀
    st = np.abs(np.abs(dx) * 0.5 * cw - 0.0062)
    lace = (1 - smooth_step(0.0014, 0.0022, st)) * smooth_step(0.56, 0.60, t) * (1 - smooth_step(0.80, 0.84, t))
    h = h + lace * 0.0014
    wear = wear * (1 - lace)
    # 통쇠 목가리개와 말아 붙인 아래 선
    g = solid > 0.5
    lip = np.exp(-(((solid - 0.5) * 10) ** 2))
    h = np.where(g, 0.0062, h) + lip * 0.0040
    tone = np.where(g, 1.0, tone) * (1 + 0.3 * lip)
    wear = np.where(g, 0.0, wear) * (1 - lip) + lip * 0.7
    return h, tone, wear, np.where(g | (lip > 0.3), 0, lace)


def net_cells(u, v, cw, ch, seed, solid, mid=None):
    """붉은 끈으로 바둑판처럼 엮은 네모진 쇳조각(유방): 끈이 겉으로 드러나 가로세로로 지나고, 만나는 자리마다 매듭.
    mid(앞 한가운데에서 옆으로 잰 거리)를 주면 가로 끈만 지나고 세로 끈과 매듭은 앞 가운데 한 줄뿐(한신의 가슴)"""
    row, cx = np.floor(v).astype(int), np.floor(u).astype(int)
    t, dx = v - row, (u - cx - 0.5) * 2
    cols = max(int(round(u.max() - u.min())), 1)
    q = np.random.default_rng(seed).random((128, 128, 6))[row % 128, (cx % cols) % 128]
    X, Y = (np.mod(u + 0.5, 1) - 0.5) * cw, (np.mod(v + 0.5, 1) - 0.5) * ch       # 가까운 모서리에서 잰 자리(미터)
    ax, ay = np.abs(X), np.abs(Y)
    rr = 0.006
    e = np.where((ax < rr) & (ay < rr), rr - np.hypot(rr - ax, rr - ay), np.minimum(ax, ay)) - 0.0010
    bev = smooth_step(0.0, 0.0034, e)
    h = (0.0016 + 0.0026 * (1 - dx**2) * (1 - (2 * t - 1) ** 2) + 0.0014 * t + (q[..., 0] - 0.5) * 0.0026 * dx + (q[..., 1] - 0.5) * 0.0024 * (t - 0.5)) * bev
    tone = (0.70 + 0.62 * q[..., 2]) * (0.35 + 0.65 * bev)
    wear = np.exp(-((e - 0.0036) / 0.0015) ** 2) * (0.40 + 0.9 * q[..., 3])
    lace = np.zeros(u.shape)
    r = 0.0027
    for k, (dd, al) in enumerate(((ax if mid is None else np.abs(mid - 0.0030), Y), (ay, X))):                         # 세로 끈 먼저, 가로 끈을 그 위에
        s = np.clip(1 - (dd / r) ** 2, 0, 1)
        on = s > 0
        tw = 0.5 + 0.5 * np.sin((al + (X if k == 0 else Y) * 0.9) / 0.0052 * 2 * np.pi)
        h = np.where(on, 0.0026 + 0.0006 * k + (0.0030 + 0.0005 * tw) * np.sqrt(s), h)
        tone = np.where(on, (0.50 + 0.55 * np.sqrt(s)) * (0.80 + 0.30 * tw), np.where(dd < r * 1.7, tone * 0.62, tone))
        lace = np.where(on, smooth_step(0.0, 0.25, s), lace)
        wear = np.where(dd < r * 1.25, 0, wear)
    dk = np.hypot(X * 1.0, Y * 1.15) / 0.0066 if mid is None else np.hypot(mid, Y * 1.1) / 0.0085
    k = np.sqrt(np.clip(1 - dk**2, 0, 1))
    fold = np.exp(-(((X + Y) / 0.0016) ** 2)) + 0.7 * np.exp(-(((X - Y * 0.4 - 0.0030) / 0.0011) ** 2))
    kn = dk < 1
    h = np.where(kn, 0.0050 + 0.0046 * k - 0.0011 * fold, h)
    tone = np.where(kn, (0.62 + 0.55 * k) * (1 - 0.35 * np.clip(fold, 0, 1)), np.where(dk < 1.25, tone * 0.72, tone))
    lace = np.where(kn, 1.0, lace)
    wear = np.where(dk < 1.2, 0, wear)
    g = solid > 0.5
    lip = np.exp(-(((solid - 0.5) * 10) ** 2))
    h = np.where(g, 0.0062, h) + lip * 0.0040
    tone = np.where(g, 0.92, tone) * (1 + 0.3 * lip)
    wear = np.where(g, 0.0, wear) * (1 - lip) + lip * 0.7
    return h, tone, wear, np.where(g | (lip > 0.3), 0, lace)


MAIL = d.get("mail") or ("net" if d.get("net") else "plate")


def inked(p, P, F, bn, uv, pxm, tone, wear, lace):
    """붓선과 농담(brushwork.py)"""
    h, w = tone.shape
    far = np.full((h, w), 1.0)
    edge = bw.rims(P, h, w, p.closed, pxm, 0.0022 if p.pat in (23, 24, 25) else 0.0017, p.k)
    if p.kind == "beast":
        D = p.dark(h, w)
        main, fine, dens, keep = bw.cloth(F, bn, pxm, p.closed, p.k, 1.6)
        fine = np.minimum(fine, (0.42 - D) * 0.006)
        return bw.pack(np.minimum(edge, main), fine, 0.55 + 0.75 * D + 0.35 * (dens - 1), keep * 0.8)
    if p.kind == "studs" or (d.get("rim") == "stud" and p.pat == 25):
        k = nd.gaussian_gradient_magnitude(gauss1(tone, p.closed), 1.0) * pxm
        fine = np.where(tone < 0.42, -0.0008, 0.0030)
        return bw.pack(edge, fine, np.clip(1.5 - 0.55 * tone, 0.3, 1.7), bw.step(0.55, 0.9, wear) * 0.7)
    if p.kind == "dragon":
        return bw.pack(edge, (tone - 0.62) * 0.004, np.clip(1.5 - 0.6 * tone, 0.4, 1.6), 0 * tone)
    if p.pat == 23:
        cw, ch = p.wide / max(np.ptp(uv[..., 0]), 1e-6), p.long / max(np.ptp(uv[..., 1]), 1e-6)
        body = p.closed and p.nr > 15
        so = 1 - smooth_step(1.02, 1.30, uv[..., 1]) if body else np.zeros((h, w))
        kind = "net" if d.get("net") or (MAIL == "row" and not body) else MAIL
        bold, line, dens, keep, red = bw.plates(kind, uv[..., 0], uv[..., 1], cw, ch, 100 + p.k, so, pxm, p.closed, np.where(P[..., 2] > 0, np.abs(P[..., 0]), 1.0) if body else None)
        return bw.pack(np.minimum(edge, bold), line, dens, keep)
    if p.pat == 24:
        cw, ch = p.wide / max(np.ptp(uv[..., 0]), 1e-6), p.long / max(np.ptp(uv[..., 1]), 1e-6)
        e, t, q = SCALE["e"] * ch, SCALE["t"], SCALE["q"]
        line, dens, keep = bw.scales(e, t, q, 1.0, pxm, p.closed, p.k)
        return bw.pack(edge, line, dens, keep)
    if p.pat == 25 or (p.pat == 38 and p.nr == 4):
        return bw.pack(edge, far, 1.0 + 0.10 * bw.grain(h, w, 0.004 * pxm, 0.02 * pxm, p.closed, p.k), 0 * tone)
    main, fine, dens, keep = bw.cloth(F, bn, pxm, p.closed, p.k)
    if p.pat in (39, 29):
        return bw.pack(edge, fine, np.clip(1.45 - 0.5 * tone, 0.4, 1.6), keep)
    return bw.pack(np.minimum(main, edge), fine, dens, keep)


gauss1 = lambda a, c: bw.gauss(a, 1.0, c)
SCALE = {}


def cavity(h, sr, ss, closed, k):
    return (h - blur(h, sr, ss, closed)) / k


hi_v, hi_f, base_n = [], [], 0
for p in parts:
    x, y, w, h, turn = p.box
    P = lift(p.P, h, w, p.closed)
    ref = lift(p.N, h, w, p.closed)
    uv = lift(p.UV, h, w, p.closed, False)
    n0 = normals(P, p.closed, ref)
    pxm = w / p.wide                          # 1미터의 점
    if p.moved is not None:
        Q = lift(p.moved, h, w, p.closed)
        Q = blur(Q, 0.8, 0.8, p.closed)
    else:
        Q = P
    bn = normals(Q, p.closed, ref)
    ht = np.zeros((h, w))
    tone = np.ones((h, w))
    wear = np.zeros((h, w))
    lace = np.zeros((h, w))
    if p.kind == "beast":
        ht = np.zeros((h, w))
        a = noise(h, w, 0.006 * pxm, p.closed, p.k, 3)
        tone = (0.80 + 0.35 * a) * (1 - 0.72 * p.dark(h, w))
        wear = 0.55 * smooth_step(0.15, 0.6, p.dark(h, w))                    # 골에는 푸르게 앉은 때 대신 짙은 때
        ht = ht + (a - 0.5) * 0.0004
    elif p.kind == "studs":
        # 못 박은 쇠띠: 위아래로 말린 테, 앞의 짐승 얼굴 곁부터 못이 돈다
        s = np.linspace(0, 1, w)[None, :].repeat(h, 0)
        lenr = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        y = lenr[:, None].repeat(w, 1)
        e = np.minimum(y, lenr[-1] - y) - 0.007
        roll = np.clip(1 - ((e - 0.0030) / 0.0030) ** 2, 0, 1) ** 0.5
        m = 14 if p.wide > 0.4 else 6
        c = np.abs(((s * m) % 1) - 0.5) / m * p.wide
        k = np.sqrt(np.clip(1 - (np.hypot(c, y - lenr[-1] / 2) / 0.0052) ** 2, 0, 1))
        a = noise(h, w, 0.010 * pxm, p.closed, p.k, 4)
        ht = 0.0022 * roll + 0.0036 * k + (a - 0.5) * 0.0006
        ring = np.exp(-((np.hypot(c, y - lenr[-1] / 2) - 0.0062) / 0.0011) ** 2)
        tone = (0.62 + 0.50 * a) * (1 + 0.45 * roll + 0.5 * k) * (1 - 0.5 * ring)
        wear = smooth_step(0.58, 0.78, a) * 0.6 * (1 - k)
    elif p.kind == "dragon":
        # 용의 몸통: 가로로 열 장씩 어긋나게 포갠 잔비늘, 배는 가로 마디
        s = np.linspace(0, 1, w)[None, :].repeat(h, 0) * 10
        r = np.linspace(0, 1, h)[:, None].repeat(w, 1) * p.long / (p.wide / 10) * 1.15
        rw = np.floor(r)
        x = np.abs(((s + 0.5 * np.mod(rw, 2)) % 1) - 0.5) * 2
        e = 0.55 + 0.45 * np.sqrt(np.clip(1 - x**2, 0, 1)) - (r - rw)
        k = smooth_step(0.0, 0.16, np.where(e > 0, e, e + 0.62))
        a = noise(h, w, 0.004 * pxm, p.closed, p.k, 3)
        ht = 0.0007 * k + 0.0003 * (r - rw) + (a - 0.5) * 0.0002
        tone = (0.42 + 0.66 * k) * (0.85 + 0.3 * a)
        wear = 0.7 * (1 - k)
    elif p.pat == 23:
        cw, ch = p.wide / max(np.ptp(uv[..., 0]), 1e-6), p.long / max(np.ptp(uv[..., 1]), 1e-6)
        body = p.closed and p.nr > 15
        so = 1 - smooth_step(1.02, 1.30, uv[..., 1]) if body else np.zeros((h, w))
        if MAIL == "row" and body:
            ht, tone, wear, lace = net_cells(uv[..., 0], uv[..., 1], cw, ch, 100 + p.k, so, np.where(P[..., 2] > 0, np.abs(P[..., 0]), 1.0))
        else:
            ht, tone, wear, lace = (plate_cells if MAIL == "plate" else net_cells)(uv[..., 0], uv[..., 1], cw, ch, 100 + p.k, so)
        big = noise(h, w, 0.08 * pxm, p.closed, p.k + 40) - 0.5
        fine = noise(h, w, 0.004 * pxm, p.closed, p.k + 80, 2)
        # 세로로 쓸린 자국: 옻이 벗겨져 쇠가 비친다(초상의 붓 자국)
        rub = nd.gaussian_filter(RNG.random((h, w)), (0.018 * pxm, 0.0022 * pxm)) ; rub = (rub - rub.mean()) / rub.std()
        ht = ht + big * 0.005 + (fine - 0.5) * 0.0004
        tone = tone * (0.86 + 0.28 * fine) * (1 + big * 0.45)
        wear = np.clip(wear * (0.5 + 0.9 * noise(h, w, 0.03 * pxm, p.closed, p.k + 60)) + smooth_step(1.5, 2.8, rub) * 0.45 * (1 - lace), 0, 1)
    elif p.pat == 24:
        ht, tone, wear, lace = scale_cells(uv[..., 0], uv[..., 1], 100 + p.k)
        big = noise(h, w, 0.09 * pxm, p.closed, p.k + 40) - 0.5
        ht = ht + big * 0.007
        fine = noise(h, w, 0.004 * pxm, p.closed, p.k + 80, 2)
        ht = ht + (fine - 0.5) * 0.0004
        tone = tone * (0.86 + 0.28 * fine) * (1 + big * 0.35)
        scr = nd.gaussian_filter(RNG.random((h, w)), (0.6, 5)) ; scr = (scr - scr.mean()) / scr.std()
        wear = np.clip(wear * (0.55 + 0.9 * noise(h, w, 0.03 * pxm, p.closed, p.k + 60)) + smooth_step(2.4, 3.4, scr) * 0.35, 0, 1)
    elif d.get("rim") == "stud" and p.pat == 25:
        lenr = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        r = (lenr / lenr[-1])[:, None].repeat(w, 1)
        q = np.abs(r - 0.5) * 2
        # 못 박은 가죽 테두리: 도톰하게 말린 두 가장자리와 둥근 쇠못, 쓸려서 희게 닳은 자리
        n = max(6, round(p.wide / 0.036))
        s = np.linspace(0, 1, w)[None, :].repeat(h, 0) * n
        c = np.abs((s % 1) - 0.5) * p.wide / n
        y = (r - 0.5) * lenr[-1]
        rr = np.hypot(c, y)
        k = np.sqrt(np.clip(1 - (rr / 0.0062) ** 2, 0, 1))
        ring = np.exp(-((rr - 0.0074) / 0.0013) ** 2)
        a = noise(h, w, 0.010 * pxm, p.closed, p.k, 4)
        roll = np.clip(1 - ((q - 0.80) / 0.20) ** 2, 0, 1) ** 0.5
        ht = 0.0016 * roll + 0.0034 * k + (a - 0.5) * 0.0010
        tone = np.clip((0.60 + 0.70 * a) * (1 + 0.35 * roll + 0.3 * k) * (1 - 0.6 * ring), 0, 1.95)
        wear = np.maximum(smooth_step(0.05, 0.35, k), 0.55 * smooth_step(0.52, 0.74, a) * roll)
    elif p.pat == 25 or p.k == (sk[0].k + 1 if sk else -1) or (p.pat == 38 and p.nr == 4):
        # 테두리: 검붉은 바탕에 금실로 마름모를 짠 비단을 접어 꿰맨 선
        s = np.linspace(0, 1, w)[None, :].repeat(h, 0) * max(6, round(p.wide / 0.034))
        lenr = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        r = (lenr / lenr[-1])[:, None].repeat(w, 1)
        m = np.abs((s % 1) - 0.5) * 2
        q = np.abs(r - 0.5) * 2
        dia = np.abs(m + q * 1.5 - 0.95)
        gold = 1 - smooth_step(0.10, 0.17, dia)
        gold = np.maximum(gold, 1 - smooth_step(0.13, 0.20, np.abs(m * 1.0 + q * 1.5)))
        edge = 1 - smooth_step(0.045, 0.065, np.abs(q - 0.80))
        gold = np.maximum(gold * (q < 0.70), edge)
        thr = 0.80 + 0.20 * np.sin((s * 11 + r * 9) * np.pi * 2)
        lace = gold
        tone = thr * (0.85 + 0.3 * noise(h, w, 0.02 * pxm, p.closed, p.k))
        pucker = np.sin(s * np.pi * 2 * 2.5 + 0.7) * np.exp(-((q - 0.86) / 0.10) ** 2)
        ht = 0.0009 * gold * thr + 0.0006 * pucker + 0.0016 * (noise(h, w, 0.03 * pxm, p.closed, p.k + 5) - 0.5)
        wear = np.zeros((h, w))
    elif p.pat in (27, 30):
        a = noise(h, w, 0.012 * pxm, p.closed, p.k, 4)
        b = noise(h, w, 0.05 * pxm, p.closed, p.k + 9, 3)
        ht = (a - 0.5) * 0.0016 + (b - 0.5) * 0.0015
        tone = 0.72 + 0.62 * a * (0.6 + 0.7 * b)
        wear = smooth_step(0.60, 0.78, a * 0.5 + b * 0.5) * 0.5
        if p.nr >= 10 and p.pat == 27:
            # 장화: 발목에서 접힌 주름
            vv = np.linspace(0, 1, h)[:, None]
            uu = np.linspace(0, 1, w)[None, :]
            f = ridge(vv * 8 + 0.8 * np.sin(2 * np.pi * uu) + 1.6 * (noise(h, w, 0.07 * pxm, p.closed, p.k + 2, 2) - 0.5))
            ht = ht + 0.0028 * f * smooth_step(0.35, 0.7, vv) * smooth_step(0, 0.1, 1 - vv)
        if p.pat == 30:
            k = np.mod(uv[..., 1] * 25 + uv[..., 0] * 1.6, 1)
            ht = ht + 0.002 * smooth_step(0.03, 0.4, k) * (1 - smooth_step(0.9, 1, k))
    elif p.pat == 32:
        s = nd.gaussian_filter(RNG.random((h, w)), (14, 0.9))
        s = (s - s.mean()) / s.std()
        ht = s * 0.0005
        tone = np.clip(1 + s * 0.22, 0.5, 1.6)
    elif p.pat in (39, 29):
        a = noise(h, w, 0.008 * pxm, p.closed, p.k, 3)
        ht = (a - 0.5) * 0.0010
        tone = 0.75 + 0.5 * a
        wear = smooth_step(0.6, 0.8, a) * 0.6
    else:
        # 천: 셈한 주름 위의 잔 구김과 올
        a = noise(h, w, 0.022 * pxm, p.closed, p.k + 3, 4)
        ht = (a - 0.5) * 0.0022
        tone = 0.90 + 0.20 * noise(h, w, 0.06 * pxm, p.closed, p.k + 8, 4)
    F = Q + bn * ht[..., None]
    fn = normals(F, p.closed, ref)
    p.fn = fn
    # 볼록한 곳은 빛바래고 골은 짙다
    prof = np.einsum("ijk,ijk->ij", F, bn)
    r1 = 0.010 * pxm
    c1 = np.einsum("ijk,ijk->ij", F - blur(F, r1, r1, p.closed), bn) / 0.004
    if p.moved is not None:
        r2 = 0.022 * pxm
        c1 = c1 * 0.5 + np.einsum("ijk,ijk->ij", F - blur(F, r2, r2, p.closed), bn) / 0.008
    tone = tone * (1 + (0.40 if p.moved is not None else 0.26) * np.tanh(c1))
    p.tone, p.wear, p.lace = tone, wear, lace
    p.ink = inked(p, P, F, bn, uv, pxm, tone, wear, lace)
    # 낮은 몸: 셈한 굴곡의 굵은 것만 자리로
    lr, lw = p.low
    sm = blur(Q, 0.42 * h / lr, 0.42 * w / lw, p.closed) if p.moved is not None else Q
    if p.moved is None and p.low == (p.nr, p.row):
        L, Ln = p.P.copy(), p.N.copy()
    else:
        L = lift(sm, lr, lw, p.closed, False)
        Ln = normals(L, p.closed, lift(p.N, lr, lw, p.closed, False))
    if p.closed:
        L[:, -1] = L[:, 0]
        Ln[:, 0] = Ln[:, -1] = unit(Ln[:, 0] + Ln[:, -1])
    ds, _ = grads(L, p.closed)
    T = ds - Ln * np.sum(ds * Ln, -1, keepdims=True)
    flat = np.linalg.norm(T, axis=-1) < 1e-7
    T[flat] = np.cross(Ln[flat], [0.31, 0.2, 0.93])
    T = unit(T)
    if p.closed:
        T[:, 0] = T[:, -1] = unit(T[:, 0] + T[:, -1])
    p.L, p.Ln, p.T = L, Ln, T
    ln = unit(lift(Ln, h, w, p.closed, False))
    tt = lift(T, h, w, p.closed, False)
    tt = unit(tt - ln * np.sum(tt * ln, -1, keepdims=True))
    bb = np.cross(ln, tt)
    tn = np.stack([np.sum(fn * tt, -1), np.sum(fn * bb, -1), np.maximum(np.sum(fn * ln, -1), 0.12)], -1)
    p.tn = unit(tn)
    # 그늘을 셈할 겉(절반 촘촘함)
    a2, b2 = max(4, h // 2), max(6, w // 2)
    H = lift(F, a2, b2, p.closed, False)
    p.ao_at = (base_n, a2, b2)
    hi_v.append(H.reshape(-1, 3))
    ii = np.arange(a2 * b2).reshape(a2, b2) + base_n
    q = np.stack([ii[:-1, :-1], ii[:-1, 1:], ii[1:, 1:], ii[1:, :-1]], -1).reshape(-1, 4)
    fnl = lift(fn, a2, b2, p.closed, False)
    test = np.cross(H[:-1, 1:] - H[:-1, :-1], H[1:, :-1] - H[:-1, :-1])
    if np.sum(test * fnl[:-1, :-1]) < 0:
        q = q[:, ::-1]
    hi_f.append(q)
    base_n += a2 * b2
print("겉면 빚기 끝: 촘촘한 점 %d" % base_n, flush=True)

# 머리 · 손발 · 상자는 그늘을 드리우기만 한다
owned = np.zeros(len(V), bool)
for p in parts:
    owned[p.at:p.at + p.n] = True
rest_tri = TRI[~owned[TRI].any(1)]

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
me = bpy.data.meshes.new("hi")
vs = np.concatenate(hi_v)
fs = np.concatenate(hi_f)
me.vertices.add(len(vs))
me.vertices.foreach_set("co", vs.astype(np.float32).ravel())
me.loops.add(len(fs) * 4)
me.loops.foreach_set("vertex_index", fs.astype(np.int32).ravel())
me.polygons.add(len(fs))
me.polygons.foreach_set("loop_start", np.arange(0, len(fs) * 4, 4, dtype=np.int32))
me.update(calc_edges=True)
me.polygons.foreach_set("use_smooth", np.ones(len(fs), bool))
ob = bpy.data.objects.new("hi", me)
sc.collection.objects.link(ob)
ex = bpy.data.meshes.new("ex")
ex.from_pydata(V.tolist(), [], rest_tri.tolist())
eo = bpy.data.objects.new("ex", ex)
sc.collection.objects.link(eo)
at = me.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
me.color_attributes.active_color = at
mt = bpy.data.materials.new("m")
me.materials.append(mt)
wd = bpy.data.worlds.new("w")
sc.world = wd
wd.light_settings.distance = 0.16
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
sc.render.bake.target = "VERTEX_COLORS"
bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
ao = np.empty(len(vs) * 4, np.float32)
me.color_attributes["ao"].data.foreach_get("color", ao)
ao = ao.reshape(-1, 4)[:, 0].astype(float)
print("그늘 굽기 끝: %.2f ~ %.2f, 가운데 %.2f" % (ao.min(), ao.max(), np.median(ao)), flush=True)

# ------------------------------------------------------------------ 그림
nrm = np.zeros((SIZE, SIZE, 3))
nrm[..., 0:2] = 0.5
nrm[..., 2] = 1
mix = np.zeros((SIZE, SIZE, 4))
mix[..., 0] = 1
mix[..., 1] = 0.5
ink = np.zeros((SIZE, SIZE, 4))
ink[..., :3] = 1, 1, 0.5
out = {k: [] for k in ("v", "n", "t", "c", "rest", "pat", "uv2", "uv", "b", "w", "i")}
cnt = 0
for p in parts:
    x, y, w, h, turn = p.box
    s, a2, b2 = p.ao_at
    A = blur(ao[s:s + a2 * b2].reshape(a2, b2), 0.7, 0.7, p.closed)
    A = 0.22 + 0.78 * np.clip(lift(A[..., None], h, w, p.closed, False)[..., 0], 0, 1) ** 0.8
    n3 = np.concatenate([p.tn[..., :2] * 0.5 + 0.5, p.tn[..., 2:]], -1)
    m4 = np.stack([A, p.tone * 0.5, p.wear, p.lace], -1)
    for img, a in ((nrm, n3), (mix, m4), (ink, p.ink)):
        if p.closed:
            a = np.concatenate([a[:, -1 - PAD:-1], a, a[:, 1:1 + PAD]], 1)
        else:
            a = np.pad(a, ((0, 0), (PAD, PAD), (0, 0)), "edge")
        a = np.pad(a, ((PAD, PAD), (0, 0), (0, 0)), "edge")
        if turn:
            a = np.swapaxes(a, 0, 1)
        img[y - PAD:y - PAD + a.shape[0], x - PAD:x - PAD + a.shape[1]] = a
    lr, lw = p.L.shape[:2]
    r = np.linspace(0, 1, lr)[:, None].repeat(lw, 1)
    c = np.linspace(0, 1, lw)[None, :].repeat(lr, 0)
    fx, fy = c * (w - 1) + 0.5, r * (h - 1) + 0.5
    if turn:
        fx, fy = fy, fx
    uv = np.stack([(x + fx) / SIZE, (y + fy) / SIZE], -1)
    soft = lambda a: lift(a, lr, lw, p.closed, False)
    out["v"].append(p.L.reshape(-1, 3))
    out["n"].append(p.Ln.reshape(-1, 3))
    out["t"].append(p.T.reshape(-1, 3))
    out["c"].append(soft(p.C).reshape(-1, 4))
    out["rest"].append(soft(p.P).reshape(-1, 3))
    out["pat"].append(np.full(lr * lw, PAT[p.at]))
    out["uv2"].append(soft(p.UV).reshape(-1, 2))
    out["uv"].append(uv.reshape(-1, 2))
    W = soft(p.W).reshape(-1, NB)
    top4 = np.argsort(-W, 1)[:, :4]
    wt = np.take_along_axis(W, top4, 1)
    out["b"].append(top4)
    out["w"].append(wt / wt.sum(1, keepdims=True))
    ii = np.arange(lr * lw).reshape(lr, lw)
    a, b, c2, e = ii[:-1, :-1].ravel(), ii[:-1, 1:].ravel(), ii[1:, 1:].ravel(), ii[1:, :-1].ravel()
    t = np.concatenate([np.stack([a, b, e], 1), np.stack([b, c2, e], 1)])
    Lf, Nf = p.L.reshape(-1, 3), p.Ln.reshape(-1, 3)
    g = np.cross(Lf[t[:, 1]] - Lf[t[:, 0]], Lf[t[:, 2]] - Lf[t[:, 0]])
    ok = np.sum(g * g, 1) > 1e-16
    flip = np.sum(g * Nf[t].sum(1), 1) > 0          # Godot는 시계 방향이 앞
    t[flip] = t[flip][:, [0, 2, 1]]
    out["i"].append(t[ok] + cnt)
    cnt += lr * lw
# 굽지 않은 것(머리 · 손발 · 상자)은 그대로
keep = np.where(~owned)[0]
m = np.full(len(V), -1)
m[keep] = np.arange(len(keep)) + cnt
out["v"].append(V[keep]); out["n"].append(N[keep]); out["t"].append(unit(np.cross(N[keep], [0.31, 0.2, 0.93])))
out["c"].append(C[keep]); out["rest"].append(V[keep]); out["pat"].append(PAT[keep]); out["uv2"].append(UV[keep])
out["uv"].append(np.full((len(keep), 2), -1.0)); out["b"].append(BI[keep]); out["w"].append(BW[keep])
out["i"].append(m[rest_tri])
res = {k: np.concatenate(v) for k, v in out.items()}
print("새 몸: 정점 %d · 삼각형 %d (전에는 %d · %d)" % (len(res["v"]), len(res["i"]), len(V), len(TRI)))
json.dump({k: np.round(v, 5).ravel().tolist() for k, v in res.items()}, open(SRC.replace(".json", "_new.json"), "w"))
from PIL import Image
im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
os.makedirs(os.path.dirname(DST) or ".", exist_ok=True)
im(nrm).save(DST + "_nrm.png")
im(mix).save(DST + "_mix.png")
im(ink).save(DST + "_ink.png")
