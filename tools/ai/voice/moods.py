"""감정 본보기: 같은 목소리로 차분할 때(c)·외칠 때(e)·슬플 때(s)·웃을 때(j)를 한 번씩 녹음해 두고, 대사를 그 녹음에 이어서 말하게 한다.
한 가지 말투의 녹음만 본으로 삼으면 모든 대사가 그 말투를 닮아 밋밋해진다(12/23 견본에서 배운 것).

  feeling(acting, 인물, 대사 이름, 글) → c·e·s·j      TEXT[말씨][감정] → 본보기 글      FEEL[감정] → 연기 지시
"""
import re

SHOUT = re.compile(r"shout|roar|bellow|battle cry|booming|thunder|(?<![a-z])loud|calling across|explosive|full-throated|barking|barked|yell|scream|rally|rage|fury|furious|outrag|indignant", re.I)
GRIEF = re.compile(r"grief|griev|sorrow|\bsob\b|sobbing|tears|weep|broken|regret|sigh|asham|shame|despair|haunted|lonely|mourn|anguish|dying|tragic|fading|heartbroken|melanchol|exhaust|defeated|disbelief|horrif|worried|heavy-hearted|wounded", re.I)
LAUGH = re.compile(r"laugh|chuckl|cackl|jolly|merry|delight|tipsy|glee|warm satisfaction", re.I)
FEEL = {
    "c": "speaking with quiet burning conviction, dramatic pauses",
    "e": "shouting at the top of the lungs across a battlefield, fierce and passionate",
    "s": "grieving, voice breaking, holding back tears, trembling breath",
    "j": "laughing heartily, delighted, loud and lively"}
TEXT = {
    "장수": dict(c="나는 물러선 적이 없소. 이 창 하나로, 여기까지 왔소. 앞으로도 그럴 것이오.", e="모두 앞으로 나아가라! 물러서지 마라! 여기서 반드시 이긴다!",
                 s="아아... 모두 떠나고 말았구나. 나 혼자, 무슨 낯으로 돌아간단 말이냐.", j="하하하! 좋다, 좋아! 오늘은 참으로 통쾌한 날이로구나!"),
    "선비": dict(c="서두르실 것 없습니다. 이기는 길은, 이미 정해져 있습니다. 저를 믿으십시오.", e="아니 됩니다! 지금 물러서시면, 천하를 잃습니다! 부디 다시 생각하십시오!",
                 s="아아... 그 사람마저, 떠났단 말입니까. 제가, 조금만 더 빨랐더라면...", j="하하하! 바로 그것입니다! 저들이, 꾀에 걸려들었습니다!"),
    "노인": dict(c="허허, 이 늙은이가 한마디 하겠네. 서두르는 사람이, 늘 먼저 넘어지는 법일세.", e="에잇! 그게 무슨 소린가! 이 늙은이 눈에 흙이 들어가기 전에는, 어림도 없네!",
                 s="아아... 이 나이까지 살아, 이런 꼴을 다 보는구나. 하늘도, 무심하시지.", j="허허허! 거 참, 재미있는 일이로구먼! 늙은이가 오래 살고 볼 일일세!"),
    "여인": dict(c="걱정하지 마세요. 저는 여기 있겠습니다. 끝까지, 곁을 지키겠어요.", e="안 됩니다! 가지 마세요! 제발, 돌아오세요!",
                 s="아아... 이제 다시는, 뵐 수 없겠지요. 부디, 저를 잊지 마세요.", j="호호, 그런 말씀을 다 하시고. 오늘은, 참 좋은 날이네요.")}


def mood(act, text):
    """연기 지시와 글에서 그 대사의 감정을 고른다"""
    if re.search(r"whisper|murmur|hushed|mock regret", act, re.I) and "!" not in text: return "c"
    if LAUGH.search(act) or "하하" in text or "허허" in text: return "j"
    if GRIEF.search(act) and "!" not in text: return "s"
    if SHOUT.search(act) or text.count("!") >= 2: return "e"
    if GRIEF.search(act): return "s"
    return "e" if text.rstrip().endswith("!") else "c"


def feeling(A, who, key, text):
    """그 대사의 감정: acting.py에 적어 둔 것(MOOD)이 먼저, 없으면 짐작"""
    return A.MOOD.get(f"{who}.{key}") or mood(A.ACT[who][key], text)
