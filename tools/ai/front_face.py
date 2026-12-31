"""정면으로 그린 붓그림(paint.py)을 영웅의 머리 앞면에 비출 그림으로 옮긴다(12/31, M4-10 — 수묵담채로 칠하는 영웅).

  python front_face.py 인물=정면그림.png[,…]     → assets/faces/<인물>_front.webp(768×1280, 앞에서 본 머리의 자리 그대로 · 투명 = 빈 종이) · data/faces3d.json의 "front"(살빛)

얼굴 틀에 좁게 펴던 앞의 길(face3d.py, 256점)은 이마와 머리선을 코드로 다시 그려야 해 바가지 머리처럼 보였다. 이 길은 이마 · 머리선 · 귀밑머리 · 수염까지
그림 그대로다: 얼굴 점 468개로 그림의 자리와 입체의 자리를 짝짓고, 얼굴 밖(머리선 · 귀 · 수염)은 그 흐름을 이어 옮긴다.
필요한 것은 face3d.py와 같다(MP=MediaPipe 0.10.21이 든 폴더). 새 그림을 만드는 것이 아니라 승인된 얼굴 붓그림을 옮겨 붙이는 일이다.
"""
import base64, json, os, sys, types
sys.path.insert(0, os.environ.get("MP", "mp"))
for _n in ("matplotlib", "matplotlib.pyplot"): sys.modules.setdefault(_n, types.ModuleType(_n))
sys.modules["matplotlib"].pyplot = sys.modules["matplotlib.pyplot"]
import cv2
import numpy as np
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "data", "faces3d.json")
W, H = 768, 1280
X0, X1, Y0, Y1 = -0.12, 0.12, 1.46, 1.86          # 그림이 덮는 자리(미터, 쉬는 자세) — src/render/brush.gdshaderinc의 bw_front와 같은 값


def marks(im):
    """얼굴 점 468개(그림의 점)"""
    from mediapipe.python.solutions import face_mesh
    h, w = im.shape[:2]
    with face_mesh.FaceMesh(static_image_mode=True, max_num_faces=1, refine_landmarks=True, min_detection_confidence=0.2) as F:
        for blur, pad in ((0, 0), (2, 0), (2, 0.25), (4, 0.4)):
            a = cv2.GaussianBlur(im, (0, 0), blur) if blur else im
            py, px = int(h * pad), int(w * pad)
            a = cv2.copyMakeBorder(a, py, py, px, px, cv2.BORDER_CONSTANT, value=(255, 255, 255)) if pad else a
            r = F.process(cv2.cvtColor(a, cv2.COLOR_BGR2RGB))
            if r.multi_face_landmarks:
                return np.array([[l.x * a.shape[1] - px, l.y * a.shape[0] - py] for l in r.multi_face_landmarks[0].landmark][:468])
    raise SystemExit("얼굴을 찾지 못함")


def solid(who):
    d = json.load(open(OUT))
    b = np.array(d["base"]).reshape(-1, 3)[:468]
    off = np.frombuffer(base64.b64decode(d["people"][who]["off"]), "<i2").reshape(-1, 3)[:468] * 0.0001
    return b + off, np.array(d["rim"])


def warp(who, P):
    """앞에서 본 자리(x, y) → 그림의 점. 얼굴 안은 점들을 따라 휘고, 밖은 고른 흐름(affine)에 가까운 테두리의 어긋남을 이어 준다"""
    V, rim = solid(who)
    A = np.hstack([V[:, :2], np.ones((468, 1))])
    k = np.linalg.lstsq(A, P, rcond=None)[0]
    left = P - A @ k                                                          # 고르게 옮기고 남은 어긋남
    pick = np.arange(0, 468, 3)
    pick = np.union1d(pick, rim)
    S, R = V[pick, :2] * 1000, left[pick]
    U = lambda r2: r2 * np.log(r2 + 1e-9)
    n = len(S)
    L = np.zeros((n + 3, n + 3))
    one = np.hstack([np.ones((n, 1)), S])
    L[:n, :n] = U(((S[:, None] - S[None]) ** 2).sum(-1)) + np.eye(n) * 900.0
    L[:n, n:] = one
    L[n:, :n] = one.T
    q = np.linalg.solve(L, np.vstack([R, np.zeros((3, 2))]))
    xx, yy = np.meshgrid(np.linspace(X0, X1, W // 4), np.linspace(Y1, Y0, H // 4))
    X = np.stack([xx.ravel(), yy.ravel()], 1)
    hull = cv2.convexHull((V[:, :2] * 1e5).astype(np.int32))[:, 0].astype(np.float64) / 1e5
    a, b = hull, np.roll(hull, -1, 0)
    t = np.clip((((X[:, None] - a) * (b - a)).sum(-1)) / ((b - a) ** 2).sum(-1), 0, 1)
    near = a + (b - a) * t[..., None]
    dd = np.linalg.norm(X[:, None] - near, axis=-1)
    i = dd.argmin(1)
    inside = np.array([cv2.pointPolygonTest((hull * 1e5).astype(np.float32).reshape(-1, 1, 2), (float(x * 1e5), float(y * 1e5)), False) >= 0 for x, y in X])
    d = np.where(inside, 0, dd[np.arange(len(X)), i])
    at = np.where(inside[:, None], X, near[np.arange(len(X)), i]) * 1000
    res = U(((at[:, None] - S[None]) ** 2).sum(-1)) @ q[:n] + np.hstack([np.ones((len(at), 1)), at]) @ q[n:]
    m = np.hstack([X, np.ones((len(X), 1))]) @ k + res * np.exp(-((d / 0.060) ** 2))[:, None]
    return cv2.resize(m.reshape(H // 4, W // 4, 2).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC)


def paperless(im, top):
    """빈 종이를 투명하게: 그림 가에서 이어진 밝은 자리. top = 이 줄보다 위는 머리털뿐"""
    g = im.min(2)
    pale = (g > 236).astype(np.uint8)
    pale = cv2.copyMakeBorder(pale, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=1)
    n, lab = cv2.connectedComponents(pale, connectivity=4)
    out = (lab == lab[0, 0])[1:-1, 1:-1]
    # 머리 둘레의 잔머리와 그 안에 갇힌 종이는 걷는다(입체에 앉으면 흰 금으로 보인다). 수염의 올은 둔다
    ink = nd.binary_opening((~out) & (g < 150), np.ones((9, 9)))
    ink = nd.binary_fill_holes(nd.binary_closing(ink | (cv2.inRange(im, (150, 150, 150), (236, 252, 255)) > 0) & ~out, np.ones((5, 5))))
    out[:top] |= ~nd.binary_erosion(ink, np.ones((5, 5)))[:top]
    a = 1 - cv2.GaussianBlur(cv2.dilate(out.astype(np.float32), np.ones((3, 3))), (0, 0), 0.8)
    # 머리털 가장자리에 남은 종이빛은 먹으로 누른다
    band = (a > 0) & ~nd.binary_erosion(a > 0.5, np.ones((3, 3)), iterations=9)
    band[top:] = False
    k = np.clip(70.0 / np.maximum(im.max(2), 1), 0, 1)[..., None]
    im = np.where(band[..., None], (im * k).astype(np.uint8), im)
    # 투명한 자리의 빛깔은 가장 가까운 붓자국으로 채운다(줄여 볼 때 흰 테가 생기지 않게)
    keep = a > 0.9
    i = nd.distance_transform_edt(~keep, return_distances=False, return_indices=True)
    return im[i[0], i[1]], a


def ear(rgb, a):
    """그림 속 귀의 자리 [귀밑머리의 x(높이 1.67) 왼쪽 · 오른쪽, 바깥 x, 아래 y, 위 y, 귀밑머리의 기울기, 끝나는 높이](미터). 좌우를 고르게 맞춘다(wardrobe.gd의 _ear_leaf)"""
    xx = np.abs(np.linspace(X0, X1, W))[None].repeat(H, 0)
    yy = np.linspace(Y1, Y0, H)[:, None].repeat(W, 1)
    skin = (a > 0.6) & (rgb.min(2) > 110) & (xx > 0.080) & (yy > 1.605) & (yy < 1.735)
    lab, n = nd.label(skin)
    boxes = []
    for s in (0, 1):
        side = np.unique(lab[:, : W // 2] if s == 0 else lab[:, W // 2:])
        best = max((k for k in side if k), key=lambda k: (lab == k).sum(), default=0)
        if best:
            m = lab == best
            boxes.append([xx[m].min(), xx[m].max(), yy[m].min(), yy[m].max()])
    if not boxes:
        return []
    b = np.array(boxes)
    y0, y1 = b[:, 2].min(), b[:, 3].max()
    # 귀와 볼 사이의 귀밑머리: 줄마다 가장 넓은 검은 띠의 가운데. 여기까지가 얼굴이고 여기서부터가 귀(비스듬하니 곧은 줄로 맞춘다)
    dark = (nd.gaussian_filter(rgb.max(2).astype(float), (3, 1)) < 105) & (a > 0.5)
    at = [[], []]
    for r in np.flatnonzero((yy[:, 0] > y0 + 0.2 * (y1 - y0)) & (yy[:, 0] < y0 + 0.9 * (y1 - y0))):
        for q, m in enumerate((np.linspace(X0, X1, W) < 0, np.linspace(X0, X1, W) > 0)):
            c = np.flatnonzero(m & (xx[0] > 0.066) & (xx[0] < 0.098))
            lab, n = nd.label(dark[r, c])
            if n:
                k = 1 + np.argmax(nd.sum(np.ones(len(c)), lab, range(1, n + 1)))
                at[q].append(xx[0, c[lab == k]].mean() - 0.2 * (yy[r, 0] - 1.67))
    k = 0.2          # 기울기는 세 사람이 비슷해 정해 두고(귓바퀴의 선을 잘못 집는 줄이 섞인다) 자리만 가운데 값으로. 그림의 두 쪽은 조금 다르다
    s = [np.median(v) for v in at]
    # 귀밑머리가 끝나는 높이: 밑에서 올라오며 검은 띠가 굵어지는 곳. 턱까지 굵으면 수염으로 이어진 사람
    line = np.where(np.linspace(X0, X1, W)[None] < 0, s[0], s[1]) + k * (np.clip(yy, 1.60, 1.73) - 1.67)
    wide = nd.uniform_filter1d((dark & (np.abs(xx - line) < 0.009)).sum(1) / 2.0, 9)
    burn = 1.54
    if wide[(yy[:, 0] > 1.60) & (yy[:, 0] < 1.62)].mean() < 16:
        burn = yy[np.flatnonzero((yy[:, 0] > 1.642) & (yy[:, 0] < 1.71) & (wide >= 13)).max(), 0]
    return [round(float(v), 4) for v in (*s, b[:, 1].max() + 0.004, y0 - 0.004, y1 + 0.004, k, burn)]


# 지울 자리(나온 그림의 점, 왼쪽 반 — 오른쪽은 뒤집어 쓴다): 옷깃과 목 뒤로 늘어진 머리
CUT = {"liubang": [(0, 735), (126, 735), (138, 800), (163, 880), (194, 960), (218, 1030), (250, 1100), (300, 1160), (330, 1200), (330, 1280), (0, 1280)],
       "xiangyu": [(0, 660), (80, 660), (112, 704), (128, 716), (134, 750), (141, 790), (150, 840), (163, 890), (185, 930), (207, 965), (230, 1010), (262, 1060), (285, 1095), (300, 1280), (0, 1280)],
       "hanxin": [(0, 745), (110, 745), (135, 800), (160, 850), (178, 900), (182, 1000), (210, 1030), (384, 1050), (384, 1280), (0, 1280)]}


def main(jobs):
    D = json.load(open(OUT))
    for w, f in jobs:
        im = cv2.imread(f)
        P = marks(im)
        rgb, a = paperless(im.copy(), int(P[(105, 334), 1].min()))
        m = warp(w, P)
        o = cv2.remap(rgb, m[..., 0], m[..., 1], cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=(255, 255, 255))
        al = cv2.remap(a.astype(np.float32), m[..., 0], m[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
        if w in CUT:
            hole = np.zeros((H, W), np.uint8)
            for s in (0, 1):
                cv2.fillPoly(hole, [np.int32([(W - 1 - x if s else x, y) for x, y in CUT[w]])], 1)
            al = al * (1 - cv2.GaussianBlur(hole.astype(np.float32), (0, 0), 1.2))
        cv2.imwrite(os.path.join(ROOT, "assets", "faces", w + "_front.webp"), np.dstack([o, np.clip(al * 255, 0, 255).astype(np.uint8)]), [cv2.IMWRITE_WEBP_QUALITY, 95])
        D["people"][w]["ear"] = ear(o, al)
        # 귀 · 목 · 손의 살빛: 이마와 볼의 가운데 빛
        q = im[tuple(np.int32([P[k, ::-1] for k in (151, 9, 50, 280, 101, 330, 205, 425)]).T)].astype(float)
        c = np.median(q, 0)
        D["people"][w]["front"] = "#%02x%02x%02x" % tuple(int(round(v)) for v in c[::-1])
        print(w, D["people"][w]["front"], "덮은 자리 %.0f%%" % (al.mean() * 100))
    json.dump(D, open(OUT, "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main([a.split("=") for a in sys.argv[1].split(",")])
