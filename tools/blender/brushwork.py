"""붓선과 농담(12/31, M4-10): 빚은 겉면에서 붓이 지나갈 길을 찾아 그림 한 장(*_ink.png)으로 굽는다. 그림을 만들어 내는 AI는 쓰지 않는다.
- R 굵은 붓선(주름의 골 · 옷의 가장자리)까지의 거리 - 반너비, ±RM미터. 0.5보다 작으면 선 안쪽
- G 가는 붓선(쇳조각 · 끈의 테)까지의 거리 - 반너비, ±RF미터
- B 물감의 농담(0.5 = 한 번 칠한 빛, 1 = 두 번 겹침, 0 = 빈 종이)
- A 남겨 둔 종이(마른 붓이 스치고 지나간 자리, 쇠의 흰 빛)
거리로 적어 두면 가까이서도 멀리서도 선의 가장자리가 또렷하고, 그늘에서 선을 굵게 할 수 있다(src/render/brush.gdshaderinc).
"""
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree

RM, RF = 0.012, 0.006


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def gauss(a, s, closed, order=0):
    s = (s, s) if np.isscalar(s) else s
    if closed:
        b = nd.gaussian_filter(a[:, :-1], s, order=order, mode=("nearest", "wrap"))
        return np.concatenate([b, b[:, :1]], 1)
    return nd.gaussian_filter(a, s, order=order, mode="nearest")


def grain(h, w, along, across, closed, seed):
    """붓털이 지나간 결(평균 0, 흩어짐 1): along · across = 길이와 너비(점)"""
    a = gauss(np.random.default_rng(seed).standard_normal((h, w)), (along, across), closed)
    return (a - a.mean()) / (a.std() + 1e-9)


def valley(hh, s, closed):
    """골의 깊이(미터)와 골짜기 한가운데의 점들(소수점 자리까지)"""
    g = lambda o: gauss(hh, s, closed, o)
    gy, gx, gyy, gxx, gxy = g((1, 0)), g((0, 1)), g((2, 0)), g((0, 2)), g((1, 1))
    lam = (gxx + gyy) / 2 + np.sqrt(((gxx - gyy) / 2) ** 2 + gxy**2)
    ax, ay, bx, by = gxy, lam - gxx, lam - gyy, gxy
    pick = ax**2 + ay**2 > bx**2 + by**2
    vx, vy = np.where(pick, ax, bx), np.where(pick, ay, by)
    n = np.sqrt(vx**2 + vy**2) + 1e-30
    vx, vy = vx / n, vy / n
    t = -(gx * vx + gy * vy) / np.maximum(lam, 1e-12)
    on = (np.abs(t * vx) <= 0.62) & (np.abs(t * vy) <= 0.62) & (lam > 0)
    return lam * s * s, on, t * vx, t * vy


def strokes(hh, pxm, closed, size, lo, hi, least, wide, seed=0):
    """골을 따라 긋는 붓선. size = 살피는 주름의 크기(미터), lo · hi = 골의 깊이(미터), least = 가장 짧은 획, wide = 가장 굵은 반너비"""
    h, w = hh.shape
    s = max(1.0, size * pxm)
    deep, on, ox, oy = valley(hh, s, closed)
    on &= deep > lo
    if closed:
        on[:, -1] = False
    lab, n = nd.label(on, np.ones((3, 3)))
    if n == 0:
        return np.full((h, w), 1.0)
    ids = np.arange(1, n + 1)
    long = nd.sum(on, lab, ids) >= least * pxm
    hard = nd.maximum(deep, lab, ids) >= hi
    on &= np.concatenate([[False], long & hard])[lab]
    y, x = np.nonzero(on)
    if len(y) == 0:
        return np.full((h, w), 1.0)
    # 획의 굵기: 골이 깊을수록 굵고, 획을 따라 천천히 변하며, 끝으로 갈수록 가늘어져 사라진다
    m = on.astype(float)
    smooth = gauss(deep * m, 0.006 * pxm, closed) / np.maximum(gauss(m, 0.006 * pxm, closed), 1e-9)
    ends = gauss(m, 0.010 * pxm, closed)
    ends = ends / np.percentile(ends[on], 60)
    press = 0.80 + 0.32 * grain(h, w, 0.022 * pxm, 0.022 * pxm, closed, seed + 5)
    k = step(lo, hi * 1.6, smooth) * np.clip(press, 0.35, 1.5)
    half = wide * (np.clip(1.30 * k * step(0.25, 0.95, ends), 0, 1.35) - 0.12)
    P = np.stack([x + ox[on], y + oy[on]], 1)
    r = half[on]
    return field(P, r, h, w, pxm, closed, RM + wide)


def field(P, r, h, w, pxm, closed, reach):
    """점들(반너비 r)까지의 거리 - 반너비(미터)"""
    if closed:
        P = np.concatenate([P, P + [w - 1, 0], P - [w - 1, 0]])
        r = np.concatenate([r, r, r])
    seed = np.ones((h, w), bool)
    q = np.round(P).astype(int)
    ok = (q[:, 0] >= 0) & (q[:, 0] < w) & (q[:, 1] >= 0) & (q[:, 1] < h)
    seed[q[ok, 1], q[ok, 0]] = False
    near = nd.distance_transform_edt(seed) < reach * pxm
    if closed:
        near |= near[:, ::-1] & False
        near[:, :int(reach * pxm) + 1] = True
        near[:, -int(reach * pxm) - 1:] = True
    yy, xx = np.nonzero(near)
    out = np.full((h, w), 1.0)
    d, i = cKDTree(P).query(np.stack([xx, yy], 1), k=min(8, len(P)), distance_upper_bound=reach * pxm * 1.5)
    if d.ndim == 1:
        d, i = d[:, None], i[:, None]
    rr = np.concatenate([r, [0]])[np.minimum(i, len(r))]
    out[yy, xx] = np.min(np.where(np.isfinite(d), d / pxm - rr, 1.0), 1)
    return out


def rims(P, h, w, closed, pxm, half, seed, sides=(True, True, True, True)):
    """겉면의 가장자리(위 · 아래 · 왼쪽 · 오른쪽)를 두르는 붓선. 고리가 오므라든 끝은 긋지 않는다"""
    out = np.full((h, w), 1.0)
    press = 1 + 0.45 * grain(h, w, 0.03 * pxm, 0.03 * pxm, closed, seed + 9)
    hw = half * np.clip(press, 0.25, 2.0)
    down = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])[:, None]
    ring = np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1)
    if sides[0] and ring[0] > ring.max() * 0.25:
        out = np.minimum(out, down - hw)
    if sides[1] and ring[-1] > ring.max() * 0.25:
        out = np.minimum(out, down[-1] - down - hw)
    if not closed:
        a = np.concatenate([np.zeros((h, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=-1), 1)], 1)
        if sides[2]:
            out = np.minimum(out, a - hw)
        if sides[3]:
            out = np.minimum(out, a[:, -1:] - a - hw)
    return out


def cloth(F, bn, pxm, closed, seed, big=1.0):
    """천: 큰 주름은 굵은 획, 잔 구김은 가는 획. 골은 물감이 고여 짙고 등은 마른 붓이 스쳐 종이가 비친다"""
    h, w = F.shape[:2]
    lift = lambda r: np.einsum("ijk,ijk->ij", F - np.stack([gauss(F[..., c], r * pxm, closed) for c in range(3)], -1), bn)
    broad, small = lift(0.030 * big**0.5), lift(0.012)
    main = strokes(broad, pxm, closed, 0.0062 * big**0.5, 0.00070 * big, 0.0018 * big, 0.052 * big, 0.0036 * big**0.35, seed)
    fine = strokes(small, pxm, closed, 0.0030, 0.00036 * big, 0.00075 * big, 0.026, 0.0013, seed + 1)
    x = np.tanh(gauss(broad, 0.004 * pxm, closed) / (0.0045 * big))
    hair = grain(h, w, 0.030 * pxm, max(0.7, 0.0011 * pxm), closed, seed + 2)
    pool = grain(h, w, 0.045 * pxm, 0.030 * pxm, closed, seed + 3)
    dens = 1.0 + 0.62 * np.clip(-x, 0, 1) - 0.34 * np.clip(x, 0, 1) + 0.035 * hair + 0.06 * pool
    keep = 0.42 * step(0.55, 1.0, x) * step(0.4, 1.6, hair + 0.9 * pool)
    return main, fine, dens, keep


def pack(main, fine, dens, keep):
    return np.stack([0.5 + main / (2 * RM), 0.5 + fine / (2 * RF), dens * 0.5, keep], -1).clip(0, 1)


# ------------------------------------------------------------------ 갑옷의 조각
def plates(kind, u, v, cw, ch, seed, solid, pxm, closed, mid=None):
    """쇳조각: 위 조각의 그늘에 든 윗자리가 짙고 아래로 고르게 옅어지며, 아랫입술에 가는 흰 빛이 선다(멀리서도 줄줄이 읽힌다).
    돌려주는 것: 굵은 선(줄마다의 그늘) · 가는 선(조각의 테) · 농담 · 남긴 종이 · 끈인가
    kind: net 붉은 끈을 바둑판처럼(유방) · plate 긴 쇳조각에 쇠띠(항우) · row 조각마다 가로 끈과 가운데 매듭(한신) · scale 비늘
    mid = 앞 한가운데에서 옆으로 잰 거리(미터, row의 세로 끈)"""
    h, w = u.shape
    row, cx = np.floor(v).astype(int), np.floor(u).astype(int)
    t, dx = v - row, (u - cx - 0.5) * 2
    cols = max(int(round(u.max() - u.min())), 1)
    q = np.random.default_rng(seed).random((128, 128, 6))[row % 128, (cx % cols) % 128]
    X, Y = (np.mod(u + 0.5, 1) - 0.5) * cw, (np.mod(v + 0.5, 1) - 0.5) * ch
    ax, ay = np.abs(X), np.abs(Y)
    far = np.full(u.shape, 1.0)
    cord = far
    bold = far
    lit = far          # 아랫입술의 흰 빛까지의 거리
    if kind == "net":
        cord = np.minimum(np.minimum(ax, ay) - 0.0027, np.hypot(X, Y * 1.15) - 0.0066)
        line = np.abs(cord) - 0.0009
        bold = np.where(Y > 0, np.abs(cord - 0.0012) - 0.0010, far)          # 끈 밑의 그늘
        lit = np.abs(np.where(Y < 0, cord, far) - 0.0034) - 0.0009
    elif kind == "plate":
        y = np.abs(t * ch - 0.0045)
        side = np.where(y > 0.0052, ax - 0.0013, far)
        band = np.abs(y - 0.0052) - 0.0008
        bold = np.abs(t * ch - 0.0108) - 0.0015                               # 쇠띠 밑의 그늘
        lit = np.maximum(np.abs((1 - t) * ch - 0.0032) - 0.0008, 0.0030 - ax)
        nail = np.abs(np.hypot(ax, t * ch - 0.0155) - 0.0047) - 0.0006
        line = np.minimum(np.minimum(side, band), nail)
        st = np.maximum(np.abs(np.abs(dx) * 0.5 * cw - 0.0062) - 0.0018, np.abs(t - 0.70) * ch - 0.12 * ch)
        cord = st
        line = np.minimum(line, np.abs(st) - 0.0005)
    elif kind == "row":
        cord = ay - 0.0030
        if mid is not None:
            knot = np.hypot(mid, Y * 1.1) - 0.0085
            cord = np.minimum(np.minimum(cord, np.abs(mid - 0.0030) - 0.0026), knot)
        side = np.where(cord > 0, ax - 0.0013, far)
        line = np.minimum(side, np.abs(cord) - 0.0009)
        bold = np.where(Y > 0, np.abs(ay - 0.0044) - 0.0014, far)             # 끈 밑의 그늘
        lit = np.maximum(np.where(Y < 0, np.abs(ay - 0.0056) - 0.0008, far), 0.0030 - ax)
        # 끈을 꼰 자국: 비스듬한 짧은 획
        tw = np.abs(np.mod((X + np.sign(cw) * Y * 1.3) / 0.0095 + 0.5, 1) - 0.5) * 0.0095
        line = np.minimum(line, np.where((ay < 0.0030) & (cord < -0.0003), tw - 0.0006, far))
        if mid is not None:
            cross = np.minimum(np.abs(mid - np.abs(Y)), 1.0) / 1.42 - 0.0007
            line = np.minimum(line, np.where(np.hypot(mid, Y * 1.1) < 0.0080, cross, far))
    else:
        line = far
    g = solid > 0.5
    lip = np.abs(solid - 0.5) * 0.05 - 0.0012
    line = np.where(g, np.maximum(lip, -1), np.minimum(line, np.where(solid > 0.02, lip, far)))
    cord = np.where(g, far, cord)
    bold = np.where(g | (cord < 0), far, bold)
    # 농담: 조각마다 다르다. 끈이나 쇠띠 바로 밑이 짙고 아래로 옅어지며, 두 모서리에 먹이 고인다
    hair = grain(h, w, 0.016 * pxm, max(0.7, 0.0010 * pxm), closed, seed + 21)
    pool = grain(h, w, 0.014 * pxm, 0.010 * pxm, closed, seed + 22)
    big = grain(h, w, 0.10 * pxm, 0.08 * pxm, closed, seed + 23)
    tone = 0.62 + 0.36 * q[..., 2]
    dens = tone * (0.62 + 0.85 * (1 - t) ** 1.8) + 0.24 * step(0.55, 1.0, dx) - 0.16 * step(0.45, 0.95, -dx) + 0.045 * hair + 0.06 * pool + 0.06 * big
    # 흰 빛: 조각의 한쪽에 세로로 길게, 끝은 붓털이 갈라진다
    at = -0.38 + 0.55 * (q[..., 3] - 0.3)
    keep = (1 - step(0.08, 0.30, np.abs(dx - at))) * step(0.22, 0.40, t) * (1 - step(0.62, 0.90, t)) * step(0.52, 0.62, q[..., 4])
    keep = 0.50 * keep * step(-0.6, 0.8, hair + 0.8 * pool)
    keep = np.maximum(keep, 0.62 * step(0.0006, -0.0004, lit) * step(-1.6, -0.4, pool + big))
    dens = np.where(g, 0.62 + 0.05 * hair + 0.10 * big, dens)
    keep = np.where(g, 0, keep)
    red = cord < 0
    dens = np.where(red, 1.0 + 0.10 * hair - 0.25 * step(0.0, 0.0022, -cord), dens)
    return bold, line, np.clip(dens, 0.08, 1.9), np.where(red, 0, keep), red


def scales(e, t, q, line_k=1.0, pxm=1000.0, closed=True, seed=0):
    """비늘: e = 가장자리까지(미터)"""
    h, w = e.shape
    hair = grain(h, w, 0.012 * pxm, max(0.7, 0.0010 * pxm), closed, seed + 31)
    dens = (0.30 + 0.70 * q) * (0.75 + 0.6 * (1 - t) ** 1.5) + 0.10 * hair
    keep = step(0.45, 0.75, t) * step(0.0016, 0.0034, e) * (1 - step(0.0044, 0.0070, e)) * step(-0.6, 0.8, hair) * step(0.35, 0.5, q)
    return e - 0.0009 * line_k, np.clip(dens, 0.08, 1.9), keep
