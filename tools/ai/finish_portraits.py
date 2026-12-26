"""초상 마무리: 원본(640×832 PNG) → 게임 그림(assets/portraits/<인물>.webp)과 얼굴 자리(data/portraits.json).

1. 가짜 낙관·글씨가 적힌 자리(BLANK)를 바탕색으로 지운다.
2. 바탕(종이)을 흰색으로 맞춘다 → 게임에서 종이색을 곱해 모두 같은 종이 위에 그린 듯 보인다.
3. 얼굴·눈·입 자리를 재서 적는다(자동으로 못 찾은 것은 FIX).
4. <인물>_alt.png(눈 감고 입 벌린 얼굴, 얼굴 자리만)이 있으면 색을 맞춰 <인물>_t.webp로 넣는다.

쓰는 법: python finish_portraits.py <원본 폴더> <alt 폴더 또는 -> <haarcascades 폴더>
"""
import glob, json, os, sys
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H = 640, 832
# 지울 자리 [x, y, 너비, 높이](원본 픽셀)
BLANK = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "portrait_fix.json"), encoding="utf-8")) if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "portrait_fix.json")) else {}


def background(im):
    """가장자리에서 이어진 밝은 종이 바탕(0/1)과, 바탕색을 2차 곡면으로 맞춘 그림"""
    f = im.astype(np.float32) / 255.0
    lum = cv2.GaussianBlur(f.mean(2), (0, 0), 1.6)
    edge = np.concatenate([lum[:40].ravel(), lum[:, :14].ravel(), lum[:300, -14:].ravel()])
    base = np.median(edge)
    ok = (lum > base - 0.075).astype(np.uint8)
    n, lab = cv2.connectedComponents(ok, connectivity=4)
    keep = set(np.unique(lab[0, :])) | set(np.unique(lab[: H * 2 // 3, 0])) | set(np.unique(lab[: H * 2 // 3, -1]))
    keep.discard(0)
    bg = np.isin(lab, list(keep)) & (ok > 0)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    x, y = xx / W - 0.5, yy / H - 0.5
    A = np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)
    m = cv2.erode(bg.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    s = m & (np.random.default_rng(1).random(m.shape) < 0.2)
    surf = np.stack([A @ np.linalg.lstsq(A[s], f[..., c][s], rcond=None)[0] for c in range(3)], -1)
    return bg, np.clip(surf, 0.4, 1.0)


def rub_out(f, bg, surf, rects):
    """낙관·글씨가 있던 네모를 바탕으로 지운다. 옷자락에 걸친 곳은 뚝 잘리지 않고, 붓이 마른 듯 들쭉날쭉 스러지게"""
    if not rects:
        return f, bg
    m = np.zeros((H, W), np.uint8)
    for x, y, w, h in rects:
        m[y:y + h, x:x + w] = 1
    rng = np.random.default_rng(3)
    wavy, hair = [(v - v.mean()) / v.std() for v in (cv2.GaussianBlur(rng.random((H, W)).astype(np.float32), (0, 0), sx, sigmaY=sy) for sx, sy in ((9, 9), (1.2, 7)))]
    d = cv2.distanceTransform(1 - m, cv2.DIST_L2, 5)                # 네모에서 밖으로 떨어진 거리
    a = np.where(m > 0, 1.0, np.clip((17 + 9 * wavy + 4 * hair - d) / 15, 0, 1)).astype(np.float32)[..., None]
    return f * (1 - a) + surf * a, bg | (a[..., 0] > 0.97)


def face_box(det, gray, fx, cid):
    """얼굴 자리 [x, y, 너비, 높이]. portrait_fix.json에 적어 둔 것이 먼저"""
    if "face" in fx:
        return fx["face"]
    for c in det:
        for nb in (6, 3, 1):
            r = [b for b in c.detectMultiScale(gray, 1.05, nb, minSize=(110, 110), maxSize=(420, 420)) if b[1] < 380]
            if r:
                return [int(v) for v in max(r, key=lambda b: b[2])]
    print("얼굴을 못 찾음:", cid)
    return [150, 145, 240, 240]


def strokes_out(u8, spots):
    """옷 위에 남은 낙서 같은 자국(가늘고 어두운 획)만 둘레 색으로 메운다. spots = [[x, y, 너비, 높이], …] — 흰 바탕의 낙관은 blank로"""
    for x, y, w, h in spots:
        dark = cv2.cvtColor(cv2.medianBlur(u8, 31), cv2.COLOR_BGR2GRAY).astype(np.int16) - cv2.cvtColor(u8, cv2.COLOR_BGR2GRAY)
        m = np.zeros(u8.shape[:2], np.uint8)
        m[y:y + h, x:x + w] = (dark[y:y + h, x:x + w] > 3) * 255
        u8 = cv2.inpaint(u8, cv2.dilate(m, np.ones((5, 5), np.uint8)), 4, cv2.INPAINT_TELEA)
    return u8


def main(src, alt, haar):
    out = os.path.join(ROOT, "assets", "portraits")
    os.makedirs(out, exist_ok=True)
    det = [cv2.CascadeClassifier(os.path.join(haar, n)) for n in ("haarcascade_frontalface_alt2.xml", "haarcascade_frontalface_default.xml")]
    eye = cv2.CascadeClassifier(os.path.join(haar, "haarcascade_eye.xml"))
    info = {}
    for fn in sorted(glob.glob(os.path.join(src, "*.png"))):
        cid = os.path.splitext(os.path.basename(fn))[0]
        im = cv2.imread(fn)
        if im.shape[:2] != (H, W):
            im = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA)
        fx = BLANK.get(cid, {})
        bg, surf = background(im)
        f = im.astype(np.float32) / 255.0
        f, bg = rub_out(f, bg, surf, fx.get("blank", []))
        box = face_box(det, cv2.cvtColor(im, cv2.COLOR_BGR2GRAY), fx, cid)
        # 살결이 아주 흰 얼굴은 바탕과 이어져 보인다 → 얼굴 자리는 바탕에서 뺀다
        yy, xx = np.mgrid[0:H, 0:W]
        bg &= ((xx - box[0] - box[2] * 0.46) / (box[2] * 0.36)) ** 2 + ((yy - box[1] - box[3] * 0.50) / (box[3] * 0.56)) ** 2 > 1.0
        g = np.clip(f / surf, 0, 1)
        soft = cv2.GaussianBlur(cv2.erode(bg.astype(np.float32), np.ones((3, 3), np.uint8)), (0, 0), 1.2)[..., None]
        lift = np.clip((g - 0.86) / 0.10, 0, 1)          # 바탕의 종이 얼룩은 흰색으로
        white = g + (1.0 - g) * lift
        g = g * (1 - soft) + white * soft
        cv2.imwrite(os.path.join(out, cid + ".webp"), strokes_out(np.uint8(np.clip(g, 0, 1) * 255 + 0.5), fx.get("ink", [])), [cv2.IMWRITE_WEBP_QUALITY, 90])
        gray = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
        x, y, w, h = box
        es = eye.detectMultiScale(gray[y:y + int(h * .6), x:x + w], 1.03, 3, minSize=(int(w * .14),) * 2, maxSize=(int(w * .36),) * 2)
        ink = np.where((cv2.GaussianBlur(g.mean(2), (0, 0), 2)[:, 60:-60] < 0.72).sum(1) >= 6)[0]     # 머리 꼭대기(갓·상투·비녀)
        info[cid] = {"face": [round((x + w / 2) / W, 4), round((y + h / 2) / H, 4), round(w / W, 4)],
                     "top": round(float(ink[0]) / H, 4) if len(ink) else 0.0, "box": box, "eyes_n": len(es)}
        a = os.path.join(alt, cid + ".png") if alt != "-" else ""
        if a and os.path.exists(a):
            info[cid].update(finish_alt(cid, a, f, surf, fx, box, out))
    fp = os.path.join(ROOT, "data", "portraits.json")
    d = json.load(open(fp, encoding="utf-8")) if os.path.exists(fp) else {}               # 이번에 만들지 않은 사람은 그대로 둔다
    d.update({k: {a: b for a, b in v.items() if a not in ("box", "eyes_n")} for k, v in info.items()})
    json.dump({k: d[k] for k in sorted(d)}, open(fp, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("그림", len(info), {k: v["box"] for k, v in info.items() if v["eyes_n"] < 2})


def changed(diff, x, y, zone, grow, bw):
    """zone(원본 픽셀) 안에서 크게 달라진 덩어리들을 감싸는 타원 [가운데 x, y, 반지름 x, y]. 없으면 None"""
    zx, zy, zw, zh = [int(v) for v in zone]
    x0, y0, x1, y1 = max(0, zx - x), max(0, zy - y), min(diff.shape[1], zx - x + zw), min(diff.shape[0], zy - y + zh)
    if x1 - x0 < 8 or y1 - y0 < 8:
        return None
    d = diff[y0:y1, x0:x1]
    on = (d > max(0.10, d.max() * 0.42)).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.dilate(on, np.ones((3, 3), np.uint8)), connectivity=8)
    big = [st[i] for i in range(1, n) if st[i][4] >= (bw * 0.035) ** 2]
    if not big:
        return None
    l, t = min(q[0] for q in big), min(q[1] for q in big)
    r, u = max(q[0] + q[2] for q in big), max(q[1] + q[3] for q in big)
    return [x + x0 + (l + r) / 2, y + y0 + (t + u) / 2, max(bw * 0.10, (r - l) / 2 * grow[0]), max(bw * 0.06, (u - t) / 2 * grow[1])]


def skin_match(o, b, s=15.0):
    """다시 그린 조각의 살빛을 곳곳에서 원본에 맞춘다: 달라진 데(눈·입)는 빼고 둘레의 색 비율을 부드럽게 번지게 해서 곱한다"""
    d = np.abs(cv2.GaussianBlur(b, (0, 0), 2.5) - cv2.GaussianBlur(o, (0, 0), 2.5))
    line = np.minimum(o.mean(2), b.mean(2)) < 0.42                                     # 먹선·수염은 살빛이 아니다
    shape = d.max(2) > 0.24
    k = 1.0 - cv2.dilate((line | shape).astype(np.float32), np.ones((3, 3), np.uint8))
    k = np.clip(k, 0.0, 1.0)[..., None] + 1e-3
    blur = lambda v: cv2.GaussianBlur(v, (0, 0), s)
    den = blur(k[..., 0])[..., None]
    r = (blur(o * k) / den) / np.maximum(blur(b * k) / den, 1e-3)
    return np.clip(b * np.clip(r, 0.62, 1.45), 0, 1)


def finish_alt(cid, a, f, surf, fx, box, out):
    """눈 감고 입 벌린 얼굴 조각: 원본과 자리·색을 맞추고 눈·입 자리를 돌려준다. (make_alt.py가 쓴 자리표 <인물>.json과 함께)"""
    r = json.load(open(a[:-4] + ".json"))["rect"]                 # 원본 픽셀 [x, y, 너비, 높이]
    x, y, w, h = r
    b = cv2.resize(cv2.imread(a), (w, h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255.0
    o = f[y:y + h, x:x + w]
    # 자리 맞추기: 다시 그리며 조금 밀리거나 커진 것을 원본에 겹친다
    ga, gb = [cv2.GaussianBlur(v.mean(2), (0, 0), 2.0) for v in (o, b)]
    m = np.eye(2, 3, dtype=np.float32)
    try:
        cc, m = cv2.findTransformECC(ga, gb, m, cv2.MOTION_AFFINE, (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 80, 1e-5), None, 5)
        b = cv2.warpAffine(b, m, (w, h), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
        if cc < 0.9 or abs(m[0, 2]) > 14 or abs(m[1, 2]) > 14:
            print("자리가 많이 다름:", cid, round(float(cc), 3), m[:, 2].round(1))
    except cv2.error as e:
        print("자리를 못 맞춤:", cid, str(e)[:80])
    # 색 맞추기: 눈·입이 아닌 곳의 평균과 퍼짐을 원본에 맞춘다
    d = np.abs(cv2.GaussianBlur(b, (0, 0), 3) - cv2.GaussianBlur(o, (0, 0), 3)).max(2)
    same = d < np.percentile(d, 55)
    for c in range(3):
        mb, sb, mo, so = b[..., c][same].mean(), b[..., c][same].std() + 1e-4, o[..., c][same].mean(), o[..., c][same].std() + 1e-4
        b[..., c] = np.clip((b[..., c] - mb) * np.clip(so / sb, 0.8, 1.25) + mo, 0, 1)
    b = skin_match(o, b)
    # 눈·입 자리: 원본과 가장 크게 달라진 곳을 찾아 넉넉한 타원으로(얼굴이 비스듬해도 맞게)
    diff = np.abs(cv2.GaussianBlur(b, (0, 0), 2.2) - cv2.GaussianBlur(o, (0, 0), 2.2)).max(2)
    bx, by, bw, bh = box
    e = fx.get("eyes") or changed(diff, x, y, [bx + bw * 0.02, by + bh * 0.20, bw * 0.90, bh * 0.34], (1.50, 2.0), bw)
    m = fx.get("mouth") or changed(diff, x, y, [bx + bw * 0.06, by + bh * 0.62, bw * 0.78, bh * 0.44], (1.65, 1.65), bw)
    e = e or [bx + bw * 0.42, by + bh * 0.37, bw * 0.40, bh * 0.14]                  # 가운데 x, y, 반지름 x, y
    m = m or [bx + bw * 0.44, by + bh * 0.80, bw * 0.26, bh * 0.15]
    b = np.clip(b / surf[y:y + h, x:x + w], 0, 1)
    cv2.imwrite(os.path.join(out, cid + "_t.webp"), np.uint8(b * 255 + 0.5), [cv2.IMWRITE_WEBP_QUALITY, 88])
    return {"alt": [round(x / W, 4), round(y / H, 4), round(w / W, 4), round(h / H, 4)],
            "eyes": [round(e[0] / W, 4), round(e[1] / H, 4), round(e[2] / W, 4), round(e[3] / H, 4)],
            "mouth": [round(m[0] / W, 4), round(m[1] / H, 4), round(m[2] / W, 4), round(m[3] / H, 4)]}


if __name__ == "__main__":
    main(*sys.argv[1:4])
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import mouth_marks
    mouth_marks.main()
