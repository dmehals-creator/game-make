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
        for x, y, w, h in fx.get("blank", []):
            f[y:y + h, x:x + w] = surf[y:y + h, x:x + w]
            bg[y:y + h, x:x + w] = True
        g = np.clip(f / surf, 0, 1)
        soft = cv2.GaussianBlur(cv2.erode(bg.astype(np.float32), np.ones((3, 3), np.uint8)), (0, 0), 1.2)[..., None]
        lift = np.clip((g - 0.86) / 0.10, 0, 1)          # 바탕의 종이 얼룩은 흰색으로
        white = g + (1.0 - g) * lift
        g = g * (1 - soft) + white * soft
        cv2.imwrite(os.path.join(out, cid + ".webp"), np.uint8(np.clip(g, 0, 1) * 255 + 0.5), [cv2.IMWRITE_WEBP_QUALITY, 90])
        gray = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
        box = fx.get("face")
        if box is None:
            for c in det:
                for nb in (6, 3, 1):
                    r = [b for b in c.detectMultiScale(gray, 1.05, nb, minSize=(110, 110), maxSize=(420, 420)) if b[1] < 380]
                    if r and box is None:
                        box = [int(v) for v in max(r, key=lambda b: b[2])]
        if box is None:
            print("얼굴을 못 찾음:", cid)
            box = [150, 145, 240, 240]
        x, y, w, h = box
        es = eye.detectMultiScale(gray[y:y + int(h * .6), x:x + w], 1.03, 3, minSize=(int(w * .14),) * 2, maxSize=(int(w * .36),) * 2)
        ink = np.where((cv2.GaussianBlur(g.mean(2), (0, 0), 2)[:, 60:-60] < 0.72).sum(1) >= 6)[0]     # 머리 꼭대기(갓·상투·비녀)
        info[cid] = {"face": [round((x + w / 2) / W, 4), round((y + h / 2) / H, 4), round(w / W, 4)],
                     "top": round(float(ink[0]) / H, 4) if len(ink) else 0.0, "box": box, "eyes_n": len(es)}
        a = os.path.join(alt, cid + ".png") if alt != "-" else ""
        if a and os.path.exists(a):
            info[cid].update(finish_alt(cid, a, f, surf, fx, box, out))
    json.dump({k: {a: b for a, b in v.items() if a not in ("box", "eyes_n")} for k, v in info.items()},
              open(os.path.join(ROOT, "data", "portraits.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("그림", len(info), {k: v["box"] for k, v in info.items() if v["eyes_n"] < 2})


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
    b = np.clip(b / surf[y:y + h, x:x + w], 0, 1)
    cv2.imwrite(os.path.join(out, cid + "_t.webp"), np.uint8(b * 255 + 0.5), [cv2.IMWRITE_WEBP_QUALITY, 88])
    bx, by, bw, bh = box
    e = fx.get("eyes", [bx + bw * 0.42, by + bh * 0.37, bw * 0.40, bh * 0.14])      # 가운데 x, y, 반지름 x, y
    m = fx.get("mouth", [bx + bw * 0.44, by + bh * 0.80, bw * 0.26, bh * 0.15])
    return {"alt": [round(x / W, 4), round(y / H, 4), round(w / W, 4), round(h / H, 4)],
            "eyes": [round(e[0] / W, 4), round(e[1] / H, 4), round(e[2] / W, 4), round(e[3] / H, 4)],
            "mouth": [round(m[0] / W, 4), round(m[1] / H, 4), round(m[2] / W, 4), round(m[3] / H, 4)]}


if __name__ == "__main__":
    main(*sys.argv[1:4])
