"""눈 깜박임·말하기용 얼굴 조각의 주문을 만든다: 원본에서 얼굴 자리를 잘라 '눈 감고 입 벌린' 같은 얼굴을 그리게 한다.

쓰는 법: python alt_jobs.py <원본 폴더> <조각 폴더> [인물...]  →  <조각 폴더>/ref/<인물>.png · <인물>.json(자리) · jobs.json
그린 결과를 <조각 폴더>/<인물>.png로 두고 finish_portraits.py에 조각 폴더를 넘기면 색·자리를 맞춰 넣는다.
"""
import json, os, sys
import cv2

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H, OUT = 640, 832, 448
PROMPT = ("Edit this ink wash portrait. Keep everything exactly the same: the same person, same head position and angle, same outlines, "
          "same beard, same hair, same clothes, same colors, same paper background, same framing. Change only two things: "
          "both eyes are gently closed with calm lowered eyelids, and the mouth is open in the middle of speaking, showing the dark inside of the mouth.")
# 수염이 없는 사람: '같은 수염'이라고 하면 없던 수염을 그려 넣는다
BARE = ("zhangliang", "baizhi", "yuji", "e_facereader", "e_granny", "e_mother", "e_hunter", "lvzhi", "e_waihuang", "e_weaver",
        "boji", "guanfuren", "qiji", "zhaozier", "lvxu", "shifen", "xiangzhuang", "tangshan", "wangao")
PROMPT_BARE = PROMPT.replace("same beard, same hair", "same smooth hairless chin and upper lip with no beard and no moustache, same hair")
# 콧수염만 있는 사람
LIP = ("guanying", "tianguang", "e_loufan", "e_taozhu", "jicheng", "liujiao", "zhouxie", "shenyiji", "feijiangjun", "yangxi", "zhangao")
PROMPT_LIP = PROMPT.replace("same beard, same hair", "same thin moustache above the lip, same smooth hairless chin and cheeks with no beard, same hair")
# 턱에는 수염이 없고 콧수염만 길고 굵은 사람(가늘다고 적으면 감은 얼굴의 콧수염이 줄어든다)
THICK = ("fukuan", "gongwei", "manqiuchen")
PROMPT_THICK = PROMPT.replace("same beard, same hair", "exactly the same long thick black moustache with the same shape, length and curled drooping ends, same smooth hairless chin with no beard, same hair")


def main(src, out, who):
    info = json.load(open(os.path.join(ROOT, "data", "portraits.json"), encoding="utf-8"))
    os.makedirs(os.path.join(out, "ref"), exist_ok=True)
    jobs = []
    for cid in who or sorted(info):
        im = cv2.resize(cv2.imread(os.path.join(src, cid + ".png")), (W, H), interpolation=cv2.INTER_AREA)
        cx, cy, fw = info[cid]["face"][0] * W, info[cid]["face"][1] * H, info[cid]["face"][2] * W
        s = int(round(min(fw * 1.5, W, H)))
        x = int(round(min(max(cx - s * 0.5, 0), W - s))); y = int(round(min(max(cy - s * 0.47, 0), H - s)))
        cv2.imwrite(os.path.join(out, "ref", cid + ".png"), cv2.resize(im[y:y + s, x:x + s], (OUT, OUT), interpolation=cv2.INTER_CUBIC))
        json.dump({"rect": [x, y, s, s]}, open(os.path.join(out, cid + ".json"), "w"))
        jobs.append({"id": cid, "seed": 5, "prompt": PROMPT_BARE if cid in BARE else PROMPT_LIP if cid in LIP else PROMPT_THICK if cid in THICK else PROMPT, "w": OUT, "h": OUT, "steps": 4, "ref": os.path.abspath(os.path.join(out, "ref", cid + ".png"))})
    json.dump(jobs, open(os.path.join(out, "jobs.json"), "w"), ensure_ascii=False, indent=1)
    print("주문", len(jobs))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
