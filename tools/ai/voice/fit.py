"""녹음이 그 사람과 그 상황에 맞는지를 한 점수로: cast.py(본 목소리)와 takes.py(대사)가 함께 쓴다.

바라는 결은 acting.py의 TYPE(사람됨마다의 높이와 축의 범위), 감정은 moods.py의 네 갈래(c 차분 · e 외침 · s 슬픔 · j 웃음).
"""
import importlib.util, math, os
from common import HERE

_s = importlib.util.spec_from_file_location("acting", os.path.join(HERE, "..", "acting.py"))
A = importlib.util.module_from_spec(_s); _s.loader.exec_module(A)
RISE = {"c": (1.0, 1.0), "e": (1.08, 1.50), "s": (.88, 1.05), "j": (1.05, 1.42)}     # 감정마다 높이의 범위가 얼마나 달라지나


def kind(who):
    return A.TYPE[A.CAST[A.SAME.get(who, who)][1]]


def pitch_off(who, mood, hz):
    """바라는 높이에서 몇 반음 벗어났나"""
    if not hz: return 6.0
    lo, hi = kind(who)["hz"]; a, b = RISE[mood]
    return max(0.0, 12 * math.log2(lo * a / hz), 12 * math.log2(hz / (hi * b)))


def type_off(who, x):
    """나이·걸걸함·굵기·용맹함이 바라는 범위에서 벗어난 만큼(나이는 15살 = 1). 여인은 남자 말로 맞춘 자라 재지 않는다"""
    t = 0.0
    for k, v in kind(who).items():
        if k == "hz": continue
        u = 15.0 if k == "나이" else 1.0
        t += max(0, v[0] - x[k]) / u + max(0, x[k] - v[1]) / u
    return t


def feel(mood, x):
    """그 감정이 얼마나 실렸나"""
    if mood == "e": return .9 * x["용맹"] + .35 * x["분노"] + .5 * x["연기"]
    if mood == "s": return 1.3 * x["슬픔"] + .5 * x["연기"] + .3 * x["떨림"] - .25 * max(0, x["호탕"]) - .25 * max(0, x["분노"] - 2)
    if mood == "j": return 1.1 * x["호탕"] + .4 * x["연기"] - .3 * max(0, x["슬픔"])
    return .8 * x["연기"] + .2 * x["용맹"]
