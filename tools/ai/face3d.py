"""초상에서 영웅의 입체 얼굴을 만든다(12/25 운영자: "영웅들의 얼굴은 초상화를 가져와서 적용").

  python face3d.py [인물,… | 없으면 wardrobe.gd의 표에 있는 모두]     → assets/faces/<인물>.webp(256×256) · data/faces3d.json(모양·살빛·머리 빛)

  python face3d.py --brow yuji     → 다 만든 얼굴 그림의 이마만 다시(MediaPipe 없이 됨)
  python face3d.py --eyes xiangyu,…     → 콧대에 가려져 번진 먼 쪽 눈만 다시(MediaPipe와 얼굴 틀 없이 됨, data/faces3d.json을 읽음)
  python face3d.py --mouth longju     → 이를 드러낸 입만 초상에서 다시 앉힘(위와 같음)

하는 일: 초상(3/4쪽을 보는 얼굴)에서 얼굴 점 468개를 찾고 → 고개를 바로 돌린 모양을 셈하고 → 그림을 얼굴 틀에 편다.
가까운 쪽 얼굴은 그대로, 가려진 먼 쪽 볼은 가까운 쪽을 뒤집어 쓴다. 두 눈은 같은 곳을 보도록 제 눈을 그대로 쓴다.
게임에서는 src/render/face3d.gd가 이것을 머리뼈에 붙인다. 병사의 얼굴은 건드리지 않는다.

필요한 것: MediaPipe 0.10.21(Apache 2.0, 얼굴 점 찾기)과 그 저장소의 canonical_face_model.obj(얼굴 틀).
  pip install --target 폴더 --no-deps mediapipe==0.10.21 numpy==1.26.4 absl-py attrs flatbuffers protobuf==4.25.8 opencv-python-headless==4.10.0.84
  MP=폴더 CANON=canonical_face_model.obj python face3d.py
새 그림을 만들어 내는 것이 아니라 이미 있는 초상(AI 붓그림, docs/AI_DISCLOSURE.md)을 옮겨 붙이는 일이다.
"""
import base64, json, os, re, sys, types
from collections import Counter
sys.path.insert(0, os.environ.get("MP", "mp"))
for _n in ("matplotlib", "matplotlib.pyplot"): sys.modules.setdefault(_n, types.ModuleType(_n))          # 그림 그리는 도우미는 안 쓴다
sys.modules["matplotlib"].pyplot = sys.modules["matplotlib.pyplot"]
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PORT, DST, OUT = (os.path.join(ROOT, *p) for p in (("assets", "portraits"), ("assets", "faces"), ("data", "faces3d.json")))
N = 256
CM, EYE, Z0 = 0.0115, 1.690, 0.061          # 얼굴 틀 1cm = 게임 0.0115m, 눈높이, 앞뒤 자리(머리뼈가 쉬는 자세의 자리)
OWN = 0.8                                    # 저마다의 얼굴 모양을 얼마나 살리나(0 = 모두 같은 틀)


_W = open(os.path.join(ROOT, "src", "render", "wardrobe.gd"), encoding="utf-8").read()          # 사람마다의 머리 빛과 수염(게임과 같은 표)
WEAR = dict(re.findall(r'^\t"(\w+)": (\{.*\}),$', _W, re.M)); TONE = dict(re.findall(r'^const (\w+) := "(#\w+)"', _W, re.M))
_G = json.load(open(os.path.join(ROOT, "data", "guests.json"), encoding="utf-8"))["people"]
FROM = {w: g["portrait"] for w, g in _G.items() if g.get("portrait")}          # 기연의 초상을 함께 쓰는 사람
CROP = {"liangsheng": (0.0, 0.0, 0.56, 1.0)}                                    # 둘이 함께 나온 초상에서 얼굴을 뜰 자리


def portrait(w):
    im = cv2.imread(os.path.join(PORT, FROM.get(w, w) + ".webp"))
    if w in CROP:
        h, k = im.shape[:2]; a, b, c, d = CROP[w]; im = im[int(b * h):int(d * h), int(a * k):int(c * k)]
    return im


def canon():
    if len(sys.argv) > 2 and sys.argv[1] in ("--brow", "--eyes", "--mouth"):          # 다 만든 그림만 손볼 때: 게임의 자료에서 틀을 되읽는다
        d = json.load(open(OUT)); b = np.array(d["base"]).reshape(-1, 3)
        return np.stack([b[:, 0] / CM, (b[:, 1] - EYE) / CM + 2.66, (b[:, 2] - Z0) / CM], 1), np.array(d["tri"]).reshape(-1, 3), np.array(d["uv"]).reshape(-1, 2)
    V, VT, T, TT = [], [], [], []
    for l in open(os.environ.get("CANON", "canonical_face_model.obj")):
        a = l.split()
        if not a: continue
        if a[0] == "v": V.append([float(x) for x in a[1:4]])
        elif a[0] == "vt": VT.append([float(x) for x in a[1:3]])
        elif a[0] == "f": T.append([int(x.split("/")[0]) - 1 for x in a[1:]]); TT.append([int(x.split("/")[1]) - 1 for x in a[1:]])
    uv = np.zeros((468, 2)); VT = np.array(VT)
    for t, q in zip(T, TT): uv[t] = VT[q]
    uv[:, 1] = 1 - uv[:, 1]
    return np.array(V), np.array(T), uv


C, TRI, UV = canon()
MIR = np.array([np.argmin(((C - c * [-1, 1, 1]) ** 2).sum(1)) for c in C])
RIM = sorted({v for e, n in Counter(tuple(sorted((t[i], t[(i + 1) % 3]))) for t in TRI for i in range(3)).items() if n == 1 for v in e})


RIMD = np.array([np.sqrt(((C[RIM] - c) ** 2).sum(1)).min() for c in C])          # 테두리까지의 거리(cm)


def fit(P, Q):
    """P를 돌리고 키우고 옮겨 Q에 맞춘다"""
    mp, mq = P.mean(0), Q.mean(0); p, q = P - mp, Q - mq
    U, D, Vt = np.linalg.svd(q.T @ p); d = np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))]); Ro = U @ d @ Vt
    s = np.trace(np.diag(D) @ d) / (p ** 2).sum(); return s, Ro, mq - s * Ro @ mp


def normals(X):
    n = np.zeros_like(X); f = np.cross(X[TRI[:, 1]] - X[TRI[:, 0]], X[TRI[:, 2]] - X[TRI[:, 0]])
    for k in range(3): np.add.at(n, TRI[:, k], f)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    return n if n[1, 2] > 0 else -n


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def spread(att):
    """점마다의 값을 얼굴 그림(N×N)에 삼각형으로 펼친다"""
    out = np.full((N, N, att.shape[1]), np.nan); u = UV * (N - 1)
    for t in TRI:
        a, b, c = u[t]; x0, y0 = np.maximum(0, np.floor(u[t].min(0) - 1)).astype(int); x1, y1 = np.minimum(N - 1, np.ceil(u[t].max(0) + 1)).astype(int)
        yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1]; d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9: continue
        w1 = ((xx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (yy - a[1])) / d; w2 = ((b[0] - a[0]) * (yy - a[1]) - (xx - a[0]) * (b[1] - a[1])) / d; w0 = 1 - w1 - w2
        m = (w0 > -.02) & (w1 > -.02) & (w2 > -.02)
        out[y0:y1 + 1, x0:x1 + 1][m] = (w0[..., None] * att[t[0]] + w1[..., None] * att[t[1]] + w2[..., None] * att[t[2]])[m]
    return out


def bake(im, P):
    """돌려줌: 얼굴 그림(BGR 0~1), 그려진 자리, 좌우를 고른 모양(cm)"""
    s, Ro, t = fit(P * [1, -1, -1], C); A = (s * (Ro @ (P * [1, -1, -1]).T)).T + t
    vis = (normals(C) @ Ro)[:, 2]; face = Ro.T @ [0, 0, 1]; near = 1 if face[0] < 0 else -1          # 그림 왼쪽을 보면 오른쪽 반이 가깝다
    M = spread(np.hstack([P[:, :2], P[MIR, :2], vis[:, None], C[:, :1] * near, C[:, 1:2]])); ok = ~np.isnan(M[..., 0]); M = np.nan_to_num(M).astype(np.float32)
    a, b = (cv2.remap(im, M[..., i], M[..., i + 1], cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE) for i in (0, 2))
    xn, y = M[..., 5], M[..., 6]; eye = cv2.GaussianBlur((1 - soft(.75, 1.25, np.hypot((xn + 3.05) / 1.75, (y - 2.55) / .85))).astype(np.float32), (0, 0), 1.5)
    k = np.maximum(np.maximum(soft(.80, .95, M[..., 4]), soft(-1.1, .1, xn)), eye * soft(.12, .35, M[..., 4]))[..., None]
    return np.clip(a * k + b * (1 - k), 0, 1), ok, (A + A[MIR] * [-1, 1, 1]) / 2, M


def colors(o, ok, M):
    """살빛(이마와 볼의 가운데 빛)과 머리 빛(귀 앞의 가장 어둡거나 흰 털)"""
    x, y = np.abs(M[..., 5]), M[..., 6]; lab = cv2.cvtColor(o.astype(np.float32), cv2.COLOR_BGR2Lab)
    m = ok & (((x < 3.2) & (y > 4.6) & (y < 6.8)) | ((x > 2.2) & (x < 4.6) & (y > -1.6) & (y < 0.8))); q = lab[m]; q = q[q[:, 0] > np.percentile(q[:, 0], 35)]
    skin = np.median(q, 0)
    m = ok & (((x > 6.2) & (y > -1) & (y < 6)) | ((np.abs(x) < 1.2) & (y < -7.2))); q = lab[m]; d = np.linalg.norm((q - skin) * [1, 1.4, 1.4], axis=1); q = q[d > np.percentile(d, 70)]
    bgr = lambda l: cv2.cvtColor(np.float32([[l]]), cv2.COLOR_Lab2BGR)[0, 0]
    return bgr(skin), bgr(np.median(q, 0)), float(np.percentile(d, 85))


def hexa(c):
    return "#%02x%02x%02x" % tuple(int(round(float(np.clip(v, 0, 1)) * 255)) for v in c[::-1])


def edge(o, ok, M, skin, hair, bare):
    """테두리: 이마와 관자놀이는 머리카락 획으로, 볼 아래는 살빛으로 이어지게(가면처럼 뚝 끊기지 않게)"""
    d = cv2.distanceTransform(ok.astype(np.uint8), cv2.DIST_L2, 5); x, y = M[..., 5], M[..., 6]; an = np.arctan2(x, y + 1.0)
    rng = np.random.RandomState(7); t = np.linspace(-np.pi, np.pi, 721); n = np.convolve(rng.rand(721), np.ones(3) / 3, "same"); n2 = np.convolve(rng.rand(721), np.ones(31) / 31, "same")
    q = np.interp(an, t, n) * .75 + (np.interp(an, t, n2) - .5) * 2.2 * .6 + .25                       # 획마다 다른 길이
    top = soft(1.2, 3.0, y); k = 1 - soft(-1.5, 1.5, d - (1.5 + 8.5 * np.clip(q, 0, 1)) * top)
    k = (k * top)[..., None]; o = o * (1 - k) + np.float32(hair) * (.55 + .5 * np.interp(an, t, n)[..., None]) * k
    s = ((1 - soft(1, 12, d)) * (1 - top) * (1.0 if bare else .35))[..., None]; return np.clip(o * (1 - s) + np.float32(skin) * s, 0, 1)


BARE = {"yuji"} | {w for w, t in WEAR.items() if '"lady": true' in t}          # 가르마를 타 이마가 드러난 사람: 그 위의 이마와 머리채는 src/render/lady.gd가 입체로 짓는다


def brow(o, M):
    """이마 가운데의 머리카락 획을 걷고 바로 아래의 살빛을 잇는다"""
    x, y = np.abs(M[..., 5]), M[..., 6]; m = (x < 3.0) & (y > 5.4) & (y < 6.4)
    k = (soft(6.2, 6.9, y) * (1 - soft(4.6, 6.0, x)))[..., None]; return o * (1 - k) + np.median(o[m], 0) * k


EYES = {"xiangyu": 2.90, "caojiu": 2.95, "longju": 2.95, "yingbu": 2.90, "zhouke": 2.86}          # 눈동자를 앉힐 자리(cm). 초상에서 먼 쪽 눈이 콧대에 가려진 사람: 펴면 눈동자가 콧대의 그늘과 눈썹까지 번진다


def eyes(o, M, to):
    """먼 쪽(그림 왼쪽) 눈을 가까운 눈을 뒤집어 다시 앉힌다. 그대로 뒤집으면 두 눈이 벌어지므로 먼저 눈동자를 눈의 가운데로 민다"""
    x, y = M[..., 5], M[..., 6]; g = o.mean(2)
    m = (np.hypot((x - 3.05) / 1.05, (y - 2.45) / .40) < 1); w = np.clip(.32 - g, 0, 1) * m
    at = float((x * w).sum() / w.sum()); move = at - to          # 눈동자가 있는 자리(cm)와 밀 만큼
    k = (1 - soft(.45, 1.35, np.abs(x - to))) * (1 - soft(.45, .80, np.abs(y - 2.45)))
    px = float(np.nanmedian(np.gradient(x, axis=1)[m]))                                                     # 점 하나의 너비(cm)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    o = cv2.remap(o.astype(np.float32), xx + (k * move / px).astype(np.float32), yy, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    e = (1 - soft(1.0, 1.45, np.hypot((x + 3.05) / 1.75, (y - 2.75) / 1.0)))[..., None] * (x < 0)[..., None]
    print("눈동자 %.2f → %.2fcm" % (at, to))
    return np.clip(o * (1 - e) + o[:, ::-1] * e, 0, 1)


# 이를 드러낸 입: 얼굴 점은 다문 입으로 찾으므로 입안이 늘어난다. 초상의 자리 → 얼굴 그림의 자리(점)를 손으로 짝지어 그대로 옮긴다
MOUTH = {"longju": [(246, 290, 98, 180), (320, 288, 157, 180), (270, 282, 127.5, 167), (271, 292, 127.5, 174), (256, 290, 110, 175.5), (300, 283, 146, 172),
                    (260, 310, 111, 190), (278, 309, 128, 191.5), (302, 308, 146, 190), (260, 317, 109, 195.5), (278, 315, 128, 197), (302, 313, 148, 195.5),
                    (258, 327, 108, 204), (281, 326, 128, 205), (310, 326, 151, 204), (250, 345, 102, 224), (281, 347, 128, 226), (318, 345, 156, 224)]}


def mouth(o, w):
    """초상의 입을 뒤집지 않고 그대로 옮긴다: 얇은 판을 휘듯(thin plate spline) 짝지은 점들을 잇는다"""
    Q = np.float64(MOUTH[w]); T = Q[:, 2:]; c = T[:, 0].min(), T[:, 0].max()
    return laid(o, portrait(w).astype(np.float32) / 255, Q[:, :2], T, [(c[0] - 1, 179), (c[0] + 8, 169), (120, 165), (135, 165), (c[1] - 8, 168), (c[1] + 1, 179), (c[1] - 1, 200), (c[1] - 6, 226), (c[0] + 6, 226), (c[0] + 1, 200)])


def laid(o, im, S, T, area):
    """im의 자리 S를 얼굴 그림의 자리 T로 얇은 판을 휘듯 옮겨 area 안에 얹는다"""
    U = lambda d2: d2 * np.log(d2 + 1e-9); n = len(S); L = np.zeros((n + 3, n + 3)); one = np.hstack([np.ones((n, 1)), T])
    L[:n, :n] = U(((T[:, None] - T[None]) ** 2).sum(-1)) + np.eye(n) * 4.0; L[:n, n:] = one; L[n:, :n] = one.T
    k = np.linalg.solve(L, np.vstack([S, np.zeros((3, 2))])); yy, xx = np.mgrid[0:N, 0:N].astype(np.float64); X = np.stack([xx.ravel(), yy.ravel()], 1)
    m = (U(((X[:, None] - T[None]) ** 2).sum(-1)) @ k[:n] + np.hstack([np.ones((len(X), 1)), X]) @ k[n:]).reshape(N, N, 2).astype(np.float32)
    a = cv2.remap(im, m[..., 0], m[..., 1], cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    h = np.zeros((N, N), np.float32); cv2.fillPoly(h, [np.int32(area)], 1.0)
    h = cv2.GaussianBlur(h, (0, 0), 1.6)[..., None]; return np.clip(o * (1 - h) + a * h, 0, 1)


# 입술의 점(왼쪽 끝에서 오른쪽 끝으로): 윗입술의 위 · 아래, 아랫입술의 위 · 아래
LIP = [[61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291], [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308], [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308], [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291]]
ROUND = [2, 97, 326, 98, 327, 164, 167, 393, 165, 391, 92, 322, 186, 410, 57, 287, 43, 273, 202, 422, 212, 432, 216, 436, 206, 426]          # 입 둘레(코 밑 · 볼)
UNDER = {18: 1.0, 83: 1.0, 313: 1.0, 182: .9, 406: .9, 106: .6, 335: .6, 200: .45, 201: .45, 421: .45, 204: .5, 424: .5, 199: .1, 208: .1, 428: .1}          # 아랫입술 밑: 벌린 만큼 따라 내려가는 정도


def gape(P):
    """입을 벌린 정도(입 너비에 견준 두 입술의 틈)"""
    return float(np.linalg.norm(P[13, :2] - P[14, :2]) / np.linalg.norm(P[61, :2] - P[291, :2]))


def smile(o, im, P):
    """이를 드러낸 입을 저절로 앉힌다: 두 입술과 그 사이를 초상에서 보이는 비율 그대로, 벌린 만큼 아랫입술을 조금 내려서"""
    u = UV * (N - 1); l = [P[i, :2] for i in LIP]; a, b, c = (np.linalg.norm(l[k + 1] - l[k], axis=1) for k in range(3)); t = a + b + c + 1e-6
    down = np.clip(gape(P) * np.linalg.norm(u[291] - u[61]) * .55, 0, 9.0); k = np.sin(np.linspace(0, np.pi, 11)) ** .6
    top, low = u[LIP[0]], u[LIP[3]] + np.stack([k * 0, k * down], 1)
    S = np.vstack([l[0], l[1][1:-1], l[2][1:-1], l[3][1:-1], P[ROUND, :2], P[list(UNDER), :2]])
    T = np.vstack([top, (top + (low - top) * (a / t)[:, None])[1:-1], (top + (low - top) * ((a + b) / t)[:, None])[1:-1], low[1:-1], u[ROUND], u[list(UNDER)] + np.array([[0, down * v] for v in UNDER.values()])])
    m = u[13]; ring = np.vstack([top, low[::-1]]); area = m + (ring - m) * [1.10, 1.0] + np.sign(ring - m) * [2.0, 3.0]
    return laid(o, im, S, T, area)


def shut(off):
    """입체의 두 입술 사이를 붙인다: 틈에 걸린 그림 한 줄이 이 전체로 늘어나지 않게. 입 둘레의 어긋남을 그대로 두고 안쪽은 이웃의 가운데값으로 편다"""
    y0 = (C[13, 1] + C[14, 1]) / 2; hit = np.hypot(C[:, 0] / 3.7, (C[:, 1] - y0) / 2.3) < 1; off = off.astype(np.float64)
    A = np.zeros((468, 468))
    for t in TRI:
        for i in range(3): A[t[i], t[(i + 1) % 3]] = A[t[(i + 1) % 3], t[i]] = 1
    L = np.diag(A.sum(1)) - A; off[hit] = np.linalg.solve(L[np.ix_(hit, hit)], -L[np.ix_(hit, ~hit)] @ off[~hit]); return off


def grow(o, ok, n=14):
    """얼굴 밖을 가장자리 빛으로 채운다(작게 줄여 볼 때 테두리가 번지지 않게)"""
    o = o.copy(); m = ok.astype(np.float32)
    for _ in range(n):
        w = cv2.blur(m, (3, 3)); f = cv2.blur(o * m[..., None], (3, 3)) / np.maximum(w, 1e-6)[..., None]; new = (m == 0) & (w > 1e-6)
        o[new] = f[new]; m[new] = 1
    o[m == 0] = o[ok].mean(0); return o


LEND = {"baosheng": "zhujia"}          # 초상에서 손이 입과 턱을 가린 사람: 닮은 수염을 지닌 사람의 입가를 빌려 살빛을 맞춘다


def lend(o, w, skin):
    """코 밑과 턱을 다른 사람의 다 만든 얼굴 그림에서 옮긴다"""
    a = cv2.imread(os.path.join(DST, LEND[w] + ".webp")).astype(np.float32) / 255; d = json.load(open(OUT))["people"][LEND[w]]["skin"]
    a = np.clip(a * (np.float32(skin) / np.float32([int(d[i:i + 2], 16) / 255 for i in (5, 3, 1)])), 0, 1)
    h = np.zeros((N, N), np.float32); cv2.fillPoly(h, [np.int32([(96, 158), (118, 152), (138, 152), (160, 158), (196, 188), (178, 226), (128, 250), (78, 226), (60, 188)])], 1.0)
    h = cv2.GaussianBlur(h, (0, 0), 4.0)[..., None]; return o * (1 - h) + a * h


DONE = {"fanmu", "xiahouying", "luojia"}          # 한 줄로 웃는 입: 앞서 만든 그대로 둔다(12/30)


def turned(P):
    """고개를 돌린 각도(도, + = 그림의 왼쪽을 봄)"""
    s, Ro, t = fit(P * [1, -1, -1], C); f = Ro.T @ [0, 0, 1]; return float(np.degrees(np.arctan2(-f[0], f[2])))


def main(who):
    from mediapipe.python.solutions import face_mesh
    os.makedirs(DST, exist_ok=True); D = {"people": {}}
    if len(sys.argv) > 1 and os.path.exists(OUT): D = json.load(open(OUT))
    g = lambda X: np.stack([X[:, 0] * CM, EYE + (X[:, 1] - 2.66) * CM, Z0 + X[:, 2] * CM], 1)
    D["tri"] = [int(v) for v in TRI.ravel()]; D["uv"] = [round(float(v), 4) for v in UV.ravel()]; D["rim"] = [int(v) for v in RIM]; D["base"] = [round(float(v), 5) for v in g(C).ravel()]
    with face_mesh.FaceMesh(static_image_mode=True, max_num_faces=1, refine_landmarks=True, min_detection_confidence=0.2) as F:
        for w in who:
            im = portrait(w); r = F.process(cv2.cvtColor(im, cv2.COLOR_BGR2RGB)); H, W = im.shape[:2]
            if not r.multi_face_landmarks: r = F.process(cv2.cvtColor(cv2.GaussianBlur(im, (0, 0), 2), cv2.COLOR_BGR2RGB))          # 획이 센 얼굴(동공)은 살짝 흐려야 찾는다
            if not r.multi_face_landmarks: print("못 찾음", w); continue
            P = np.array([[l.x * W, l.y * H, l.z * W] for l in r.multi_face_landmarks[0].landmark][:468])
            o, ok, sym, M = bake(im.astype(np.float32) / 255, P); skin, hair, far = colors(o, ok, M)
            wear = WEAR.get(w, ""); hc = re.search(r'"hair": ("#\w+"|\w+)', wear); hc = hc.group(1).strip('"') if hc else "BLACK"; hc = hc if hc[0] == "#" else TONE[hc]
            o = edge(o, ok, M, skin, [int(hc[i:i + 2], 16) / 255 for i in (5, 3, 1)], "jaw" not in wear)
            if w in BARE: o = brow(o, M)
            if w in EYES: o = eyes(o, M, EYES[w])
            open_ = w not in MOUTH and w not in DONE and gape(P) > .07
            if w in MOUTH: o = mouth(o, w)
            elif w in LEND: o = lend(o, w, skin)
            elif open_: o = smile(o, im.astype(np.float32) / 255, P)
            cv2.imwrite(os.path.join(DST, w + ".webp"), (grow(o, ok) * 255 + .5).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])
            keep = 1 - soft(-1.0, 1.5, C[:, 1]) * (1 - soft(0.0, 2.6, RIMD))                               # 머리선 쪽 테두리는 모두 같은 자리
            off = (sym - C) * keep[:, None] * OWN * CM * 10000; off = shut(off) if w in MOUTH or open_ else off
            off = np.clip(np.round(off), -32000, 32000).astype("<i2")          # 틀에서 벗어난 만큼(0.1mm)
            D["people"][w] = {"off": base64.b64encode(off.tobytes()).decode(), "skin": hexa(skin), "hair": hexa(hair)}
            print("%-13s 살빛 %s 머리 %s(%.0f) 입 %.2f%s · 고개 %.0f도" % (w, hexa(skin), hexa(hair), far, gape(P), " 벌림" if open_ else "", turned(P)))
    json.dump(D, open(OUT, "w"), ensure_ascii=False, separators=(",", ":")); print("사람", len(D["people"]), os.path.getsize(OUT) // 1024, "KB")


def redo(who, what):
    M = spread(np.hstack([np.zeros((468, 5)), C[:, :2]])); ok = ~np.isnan(M[..., 5]); M = np.nan_to_num(M, nan=-99.0)
    for w in who:
        f = os.path.join(DST, w + ".webp"); o = cv2.imread(f).astype(np.float32) / 255
        cv2.imwrite(f, (grow({"--brow": lambda: brow(o, M), "--eyes": lambda: eyes(o, M, EYES.get(w, 2.95)), "--mouth": lambda: mouth(o, w)}[what](), ok) * 255 + .5).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 92])
        if what != "--mouth": continue
        D = json.load(open(OUT)); off = np.frombuffer(base64.b64decode(D["people"][w]["off"]), "<i2").reshape(-1, 3)
        D["people"][w]["off"] = base64.b64encode(np.round(shut(off)).astype("<i2").tobytes()).decode(); json.dump(D, open(OUT, "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] in ("--brow", "--eyes", "--mouth"): redo(sys.argv[2].split(","), sys.argv[1]); sys.exit()
    main(sys.argv[1].split(",") if len(sys.argv) > 1 else sorted(WEAR))
