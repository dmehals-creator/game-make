"""입의 자리 적기: data/portraits.json의 인물마다 "lips"(벌린 입 안쪽)와 "grin"(늘 이를 보이고 웃는 얼굴)을 넣는다.

lips = [가운데 x, 위 y, 아래 y, 너비의 반, 다문 입의 줄 y] — 그림(640×832)을 1로 본 값.
"round" = 오·우 때 얼마나 오므릴까(없으면 1). 입꼬리가 턱선·바탕에 가까운 얼굴은 많이 오므리면 턱선이 함께 끌려오므로 덜 오므린다.
게임(src/ui/portrait.gdshaderinc)은 벌린 입 그림 한 장을 이 자리에 맞춰 줄이고 오므려 '조금 연 입·아·오·우·이'를 만든다.
저절로 못 찾은 것은 portrait_fix.json의 "lips": [x, y, 너비, 높이](픽셀)와 "grin": true, "round": 0.25~1로 적는다.

쓰는 법: python mouth_marks.py [확인용 그림.png]   (finish_portraits.py가 끝에 저절로 부른다)
"""
import json, os, sys
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H = 640, 832


def load(cid, inf):
    """다문 얼굴 C와, 벌린 입 조각을 제자리에 얹은 얼굴 O"""
    p = os.path.join(ROOT, "assets", "portraits", cid)
    C = cv2.imread(p + ".webp"); t = cv2.imread(p + "_t.webp")
    x, y, w, h = [int(round(v)) for v in (inf["alt"][0] * W, inf["alt"][1] * H, inf["alt"][2] * W, inf["alt"][3] * H)]
    O = C.copy()
    t = cv2.resize(t, (w, h), interpolation=cv2.INTER_AREA if t.shape[0] > h else cv2.INTER_CUBIC)
    y2, x2 = min(H, y + h), min(W, x + w)
    O[y:y2, x:x2] = t[:y2 - y, :x2 - x]
    return C, O


def gray(im, s):
    return cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255, (0, 0), s)


def opening(C, O, inf):
    """벌린 입의 안(어둡고, 다물었을 때는 덜 어두웠던 덩어리) [x, y, 너비, 높이]"""
    lc, lo = gray(C, 1.2), gray(O, 1.2)
    mx, my, rx, ry = inf["mouth"][0] * W, inf["mouth"][1] * H, inf["mouth"][2] * W, inf["mouth"][3] * H
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    ell = ((xx - mx) / (rx * 0.95)) ** 2 + ((yy - my) / (ry * 0.98)) ** 2 < 1
    dark = ((lo < 0.42) & (lc - lo > 0.10) & ell).astype(np.uint8)
    dark = cv2.morphologyEx(dark, cv2.MORPH_CLOSE, np.ones((5, 9), np.uint8))
    n, _, st, cen = cv2.connectedComponentsWithStats(dark, connectivity=8)
    best = None
    for i in range(1, n):
        dx, dy = (cen[i][0] - mx) / rx, (cen[i][1] - my) / ry
        s = st[i, 4] * max(0.05, 1 - 0.8 * (dx * dx + dy * dy)) * min(1.0, st[i, 2] / max(1, st[i, 3]) / 1.1)
        if best is None or s > best[0]:
            best = (s, i)
    return None if best is None else [int(v) for v in st[best[1], :4]]


def shut_line(C, box):
    """다문 입의 줄: 그 언저리에서 가장 어두운 가로줄"""
    x, y, w, h = box
    y0 = int(y - h * 0.35)
    p = gray(C, 1.0)[y0:int(y + h), int(x + w * 0.22):int(x + w * 0.78)].mean(1)
    return y0 + int(np.argmin(p))


def room(O, box):
    """입꼬리에서 얼굴 밖(흰 바탕)까지 남은 자리 ÷ 입 너비의 반: 왼쪽과 오른쪽 가운데 좁은 쪽"""
    x, y, w, h = box; m = (cv2.GaussianBlur(O.min(axis=2).astype(np.float32) / 255, (0, 0), 1.5) > 0.94).astype(np.uint8); best = 9.0
    n, lab = cv2.connectedComponents(cv2.erode(m, np.ones((3, 3), np.uint8)))          # 흰 살빛·이가 아니라 그림 가장자리에 이어진 바탕만
    out = set(np.unique(np.concatenate([lab[0], lab[:, 0], lab[:, -1]]))) - {0}; m = np.isin(lab, list(out))
    for yy in range(int(y - h * 0.2), min(H, int(y + h * 1.7)), 3):
        for x0, step in ((x, -1), (x + w, 1)):
            run = 0
            for i in range(int(w * 1.2)):
                k = x0 + step * i
                if not 0 <= k < W: break
                run = run + 1 if m[yy, k] else 0
                if run >= 7: best = min(best, (i - 7) / (w / 2)); break
    return best


def main(sheet=""):
    fp = os.path.join(ROOT, "data", "portraits.json")
    d = json.load(open(fp, encoding="utf-8"))
    fix = json.load(open(os.path.join(ROOT, "tools", "ai", "portrait_fix.json"), encoding="utf-8"))
    cells = []
    for cid, inf in d.items():
        inf.pop("lips", None); inf.pop("grin", None); inf.pop("round", None)
        if "alt" not in inf:
            continue
        C, O = load(cid, inf)
        b = fix.get(cid, {}).get("lips") or opening(C, O, inf)
        if b is None:
            print("입을 못 찾음:", cid)
            continue
        x, y, w, h = b
        yc = min(max(shut_line(C, b), y), y + h)
        inf["lips"] = [round((x + w / 2) / W, 4), round(y / H, 4), round((y + h) / H, 4), round(w / 2 / W, 4), round(yc / H, 4)]
        k = fix.get(cid, {}).get("round") or round(float(np.clip((room(O, b) - 0.12) / 0.55, 0.25, 1.0)), 2)
        if k < 1: inf["round"] = k; print("덜 오므릴 얼굴", cid, k)
        if fix.get(cid, {}).get("grin"):
            inf["grin"] = True
        if sheet:
            s = int(max(120, w * 2.6)); x0, y0 = max(0, int(x + w / 2 - s / 2)), max(0, int(y + h / 2 - s * 0.45))
            two = []
            for im in (C, O):
                q = im.copy()
                cv2.rectangle(q, (x, y), (x + w, y + h), (0, 0, 255), 1); cv2.line(q, (x, yc), (x + w, yc), (255, 120, 0), 1)
                two.append(cv2.resize(q[y0:y0 + s, x0:x0 + s], (150, 150), interpolation=cv2.INTER_CUBIC))
            c = np.hstack(two); cv2.putText(c, cid + " %dx%d" % (w, h), (3, 12), 0, 0.4, (0, 0, 200), 1); cells.append(c)
    json.dump(d, open(fp, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("입 자리", sum("lips" in v for v in d.values()), "/", len(d))
    if sheet:
        while len(cells) % 5:
            cells.append(np.full((150, 300, 3), 255, np.uint8))
        cv2.imwrite(sheet, np.vstack([np.hstack(cells[i:i + 5]) for i in range(0, len(cells), 5)]))


if __name__ == "__main__":
    main(*sys.argv[1:2])
