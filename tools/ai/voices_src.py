"""인물 목소리의 성격(voice)과 대사(lines). 실행하면 data/voices.json(게임이 읽는 대사 글)을 만든다.

- 목소리는 모두 글로만 설명해 새로 만든 것이다. 실제 사람(배우·성우·유명인)의 목소리를 흉내 내지 않는다.
- 대사는 새로 쓴 것. 『사기』·『한서』에 나오는 말은 원전에서 직접 옮겨 짧게 다듬었다(다른 작품의 문장을 쓰지 않는다).
- 대사 이름: hello 인사(명부) · join 합류 · refuse 거절 · ok 명령 대답 · recruit 설득하러 갔을 때 · enter 적장 등장 · fall 적장 쓰러짐
  · betray 배신 · ev_<사건> 사건 장면 · b_* 싸움터의 한신 · news_* 소하의 보고
- sig: 목소리를 고를 때 쓰는 대표 대사(이 녹음을 본으로 삼아 나머지를 같은 목소리로 만든다).
"""
import json, os

V = {
 "liubang": ("A Korean man in his early fifties, warm husky baritone, relaxed and easygoing, sly humor, a charismatic village boss who became a king", "hello", {
  "hello": "허허, 이리 와 앉게. 술은 내가 사지.",
  "ok": "좋아, 내가 직접 나서지!",
  "recruit": "자네가 있어 주면 든든하겠네. 나와 함께 가세.",
  "recruit2": "내 술 한 잔 받게. 그리고, 천하를 같이 얻어 보세.",
  "ev_emperor_yi": "의제께서, 강 위에서 돌아가셨다고?",
  "ev_defeat_nanzheng": "아직 끝난 게 아닐세. 산이 있으면, 다시 넘으면 되지."}),
 "xiaohe": ("A Korean man in his fifties, calm dignified mid-low voice, precise and dependable, a trusted chief minister", "hello", {
  "hello": "살림은 제가 맡겠습니다. 왕께서는 앞만 보십시오.",
  "ok": "곧 시행하겠습니다.",
  "recruit": "한왕께서는 사람을 알아보십니다. 부디 함께해 주십시오.",
  "news": "이번 달 소식입니다.",
  "news_harvest": "가을걷이가 끝났습니다. 곳간이 든든합니다.",
  "news_bad": "전하, 좋지 않은 소식이 있습니다.",
  "ev_homesick": "병사들이 고향 노래를 부르며 밤마다 달아납니다. 대장군을 세워 기강을 잡으셔야 합니다.",
  "ev_hanxin_flees": "한신 같은 사람은 나라 안에 둘도 없는 선비입니다. 천하를 다투시려면 한신이 있어야 합니다. 제가 직접 쫓아가겠습니다.",
  "ev_dengtan": "대장을 세우는 일을 아이 부르듯 하십니까. 단을 쌓고, 예를 갖추셔야 합니다."}),
 "zhangliang": ("A refined, soft-spoken Korean man in his forties, light gentle tenor voice, calm, slow and intelligent", "join", {
  "join": "이제부터 제 꾀는 모두 왕의 것입니다.",
  "ok": "꾀는 이미 서 있습니다.",
  "recruit": "천하의 형세는 이미 기울었습니다. 한으로 오시지요.",
  "ev_plank": "왕께서는 어찌 지나온 잔도를 불태워 끊지 않으십니까. 동쪽으로 돌아갈 뜻이 없음을 보이시면, 항왕의 마음이 놓일 것입니다.",
  "ev_zhangliang_letter": "한왕은 관중만 얻으면 멈출 뿐, 감히 동쪽으로 오지 못합니다.",
  "ev_chu_turns_back": "제나라가 다시 일어났습니다. 항왕은 돌아설 수밖에 없습니다."}),
 "fankuai": ("A huge burly Korean man in his forties, very deep rough gravelly booming voice, hearty and loud", "hello", {
  "hello": "고기와 술만 있으면, 천 명도 두렵지 않소!",
  "ok": "맡겨만 주시오!"}),
 "xiahouying": ("A Korean man in his forties, warm steady clear baritone, brisk and friendly, reliable charioteer", "hello", {
  "hello": "제 수레에 타십시오. 어디든 모시겠습니다.",
  "ok": "바로 달려가겠습니다!",
  "recruit": "저도 맨몸으로 따라나선 사람입니다. 후회는 없었습니다.",
  "ev_weibao_joins": "위표는 이익을 따라 움직이는 사람입니다. 우리가 지면, 가장 먼저 돌아설 것입니다."}),
 "caoshen": ("A Korean man in his late forties, firm low battle-hardened voice, confident veteran general", "hello", {
  "hello": "제 몸의 흉터가 제가 오른 성벽의 수입니다.",
  "ok": "성벽 위에 먼저 오르겠습니다."}),
 "zhoubo": ("A taciturn Korean man in his forties, heavy deep slow voice, blunt and plain-spoken", "hello", {
  "hello": "말은 서툴지만, 맡은 자리는 지킵니다.",
  "ok": "알겠소.",
  "ev_chenping_comes": "진평은 장수들에게 금을 받은 자입니다. 믿을 수 없습니다!"}),
 "guanying": ("A Korean man in his early thirties, sharp bright tenor, quick, proud and daring cavalry officer", "hello", {
  "hello": "비단을 팔던 손으로, 이제 적진을 가릅니다.",
  "ok": "말을 준비하라!"}),
 "lishang": ("A Korean man in his mid forties, sturdy husky voice, practical and frank militia captain", "hello", {
  "hello": "사천 명을 이끌고 왔습니다. 헛되이 쓰지 않겠습니다.",
  "ok": "제 사람들을 데려가겠습니다."}),
 "liyiji": ("An eccentric cheerful old Korean man over sixty, raspy thin elderly voice, slightly tipsy, playful and theatrical", "hello", {
  "hello": "허허, 이 늙은이를 미친 서생이라 부르던가? 세 치 혀로 성을 얻어 주지.",
  "ok": "혀가 근질근질하던 참이오!",
  "recruit": "좋은 새는 나무를 가려 앉는 법. 썩은 가지에 앉아 있을 셈인가?",
  "ev_surrender_offer": "받아들이시면 피를 흘리지 않고 두 땅을 얻습니다. 다만 저들은, 바람 따라 눕는 풀입니다.",
  "ev_henan_submits": "하남왕이 낙양을 들고 찾아왔습니다. 받으시렵니까?"}),
 "luwan": ("A Korean man in his fifties, light amiable slightly nasal voice, chatty and loyal childhood friend", "hello", {
  "hello": "한마을에서 한날에 태어났소. 형님 일이 곧 내 일이오.",
  "ok": "형님 일이라면 해야지!"}),
 "jixin": ("A Korean man in his late thirties, plain honest low voice, solemn and utterly loyal", "hello", {
  "hello": "왕을 위해서라면, 이 목숨 아깝지 않습니다.",
  "ok": "목숨을 걸고 하겠습니다."}),
 "hanxin": ("A Korean man in his late twenties, low cool confident baritone, sharp and composed, a brilliant young general", "hello", {
  "hello": "군사는 많을수록 좋습니다. 얼마든지 맡겨 주십시오.",
  "ok": "이미 이긴 싸움입니다.",
  "join": "저를 대장으로 쓰시겠다면, 천하를 드리겠습니다.",
  "ev_hanzhong_dui": "항왕이 성내어 소리치면 천 사람이 엎드리지만, 어진 장수에게 일을 맡기지 못합니다. 이는 필부의 용기입니다. 격문 한 장이면, 삼진을 평정할 수 있습니다.",
  "ev_victory": "관중이 한의 것이 되었습니다. 이제, 동쪽입니다.",
  "b_start_jx": "물을 등졌다. 이제 물러설 곳은 없다!",
  "b_start": "대열을 갖춰라. 한 번에 무너뜨린다!",
  "b_start_defend": "한 걸음도 내주지 마라. 여기서 막는다!",
  "b_start_siege": "성문을 연다. 나를 따르라!",
  "b_start_ambush": "소리 없이 다가가라. 지금이다!",
  "b_ult": "배수, 일격!",
  "b_ult2": "물러설 곳은, 없다!",
  "b_charge": "돌격하라!",
  "b_hold": "물러서지 마라! 지켜라!",
  "b_volley": "쇠뇌, 쏘아라!",
  "b_signal": "지금이다, 신호를 올려라!",
  "b_flags": "보아라! 조의 진은 이미 우리 것이다!",
  "b_chase": "적이 무너진다. 쫓아라!",
  "b_duel": "그대가 대장인가. 오라!",
  "b_felled": "적장을 베었다!",
  "b_low": "아직이다. 여기서 끝나지 않는다.",
  "b_win_jx": "오늘 조를 깨뜨렸다. 모여서 밥을 먹자.",
  "b_win": "우리가 이겼다! 백성은 건드리지 마라.",
  "b_lose": "분하다. 물러나라!"}),
 "zhanghan": ("A Korean man in his fifties, grave weary deep voice, stern and dignified, a defeated empire's last great general", "enter", {
  "enter": "진의 마지막 장수가 여기 있다. 넘어와 보아라.",
  "fall": "진이 무너지던 날, 나도 함께 죽었어야 했다.",
  "join": "한 번 무너진 장수요. 그래도 쓰겠다면, 칼을 들겠소.",
  "refuse": "두 번 무릎 꿇을 수는 없소. 베시오."}),
 "zhangping": ("A Korean man in his thirties, loud hot-headed mid-pitched voice, stubborn younger brother", "enter", {
  "enter": "형님의 땅이다! 한 발짝도 못 들어온다!",
  "fall": "형님, 면목이 없습니다.",
  "join": "형님을 해치지 않는다면, 따르겠소.",
  "refuse": "형님을 두고 어딜 가란 말이냐!"}),
 "zhaoben": ("A Korean man in his forties, harsh sneering voice, haughty officer", "enter", {
  "enter": "산골 군대가 제법 멀리 왔구나. 돌려보내 주마!",
  "fall": "말도 안 된다. 언제 산을 넘어왔단 말이냐!",
  "join": "진도 옹도 나를 버렸소. 한은 다르겠지.",
  "refuse": "아직 옹왕께 진 빚이 남았소."}),
 "neishibao": ("A Korean man in his fifties, dry formal bureaucratic voice, conscientious old magistrate", "enter", {
  "enter": "함양은 진의 도읍이다. 도적에게는 열지 않는다.",
  "fall": "성문을, 지키지 못했구나.",
  "join": "함양 백성을 다치게 하지 마시오. 그러면 따르겠소.",
  "refuse": "나는 함양을 맡은 관리요. 돌아가시오."}),
 "simaxin": ("A Korean man in his fifties, smooth oily cunning voice, soft and calculating", "join", {
  "enter": "꼭 이래야 하겠소? 말로 풀 수도 있을 것을.",
  "fall": "잠깐, 잠깐! 항복하겠소!",
  "join": "현명한 사람은 때를 알지요. 한왕을 모시겠소.",
  "refuse": "글쎄, 값이 좀 맞지 않는구려.",
  "betray": "원망은 마시오. 바람이 바뀌었을 뿐이오."}),
 "dongyi": ("A Korean man in his forties, gruff hoarse voice, nervous and rough opportunist", "enter", {
  "enter": "고노의 활을 맛보아라! 한 놈도 들이지 마라!",
  "fall": "또 지는 쪽에 섰단 말인가.",
  "join": "한 번 더 깃발을 바꾸지. 이번이 마지막이오.",
  "refuse": "항왕이 알면 내 목이 날아가오. 안 되오!",
  "betray": "초가 이길 것 같소. 먼저 가겠소."}),
 "shenyang": ("A Korean man in his forties, urbane smiling merchant-like voice, polite and slippery", "join", {
  "enter": "낙양은 장사하는 도시요. 칼은 넣어 두시오!",
  "fall": "낙양의 재물은, 건드리지 마시오.",
  "join": "낙양과 함께, 저도 한에 맡기겠습니다.",
  "refuse": "하남왕 자리를 내놓으라는 말씀이오? 허허."}),
 "weibao": ("A Korean man around forty, vain aristocratic high-strung tenor voice, fickle prince", "join", {
  "enter": "위나라 왕족의 칼을 받아라!",
  "fall": "분하다! 점쟁이 말이 틀렸단 말이냐!",
  "join": "천하가 한쪽으로 기우니, 위도 함께 가겠소.",
  "refuse": "한왕은 사람을 종처럼 꾸짖는다지? 그런 자는 싫소.",
  "betray": "형세가 바뀌었소. 나는 위로 돌아가겠소."}),
 "baizhi": ("A Korean man in his mid twenties, youthful cocky bright voice, overconfident young commander", "enter", {
  "enter": "한신이 별거냐! 내가 상대해 주마!",
  "fall": "젖내 난다더니, 정말 그랬구나.",
  "join": "부끄럽지만, 제대로 배우고 싶습니다.",
  "refuse": "젖내 난다고 놀린 왕을 섬기라고? 싫소!"}),
 "fengjing": ("A Korean man in his thirties, crisp composed low tenor, disciplined cavalry officer", "join", {
  "enter": "기병, 앞으로! 단숨에 밟아 버려라!",
  "fall": "말이, 더는 달리지 못하는구나.",
  "join": "아버지는 진의 장수였습니다. 저는 한의 기병이 되겠습니다.",
  "refuse": "주인을 바꾸는 말은 없소."}),
 "xiangyu": ("A Korean warlord around thirty, extremely powerful deep thunderous chest voice, fierce and proud", "enter", {
  "enter": "내가 서초패왕 항우다! 덤빌 자는 앞으로 나오라!",
  "fall": "하늘이 나를 버렸을 뿐, 내가 진 것이 아니다!",
  "hello": "힘은 산을 뽑고, 기개는 세상을 덮는다.",
  "ev_chu_invasion": "유방, 이 시골뜨기가 감히! 내 앞에 무릎 꿇어라!"}),
 "fanzeng": ("A Korean man over seventy, creaky sharp elderly voice, stern and shrewd old strategist", "ev_chu_warning", {
  "ev_chu_warning": "한왕을 그대로 두면 천하를 잃습니다. 서쪽을 살피십시오.",
  "enter": "내 일흔 해 꾀를 넘어 보거라.",
  "fall": "어린 왕과는, 큰일을 꾀할 수 없구나."}),
 "longju": ("A Korean man in his thirties, roaring boastful deep voice, wild and fearless", "enter", {
  "enter": "한신? 가랑이 밑을 긴 겁쟁이 아니냐!",
  "fall": "겁쟁이에게, 내가 졌다고?",
  "join": "패왕을 이긴 주인이라면, 한번 모셔 보지.",
  "refuse": "패왕의 장수는 항복하지 않는다!"}),
 "zhonglimei": ("A Korean man in his late thirties, quiet grim baritone, honest and melancholic warrior", "enter", {
  "enter": "한신, 벗으로 마시던 술은 잊겠네. 오게.",
  "fall": "자네라면, 져도 부끄럽지 않군.",
  "join": "자네가 부르니 가겠네. 벗을 믿어 보지.",
  "refuse": "벗은 벗이고, 주인은 주인일세."}),
 "jibu": ("A Korean man in his forties, upright resonant baritone, solemn man of his word", "join", {
  "enter": "지키겠다 했으니, 목이 떨어져도 지킨다.",
  "fall": "약속을, 끝까지 지키지 못했구나.",
  "join": "좋소. 내 한 번 승낙은, 황금 백 근보다 무겁소.",
  "refuse": "이미 항왕께 약속한 몸이오."}),
 "xiangbo": ("A Korean man in his fifties, gentle hesitant soft voice, kind and uneasy nobleman", "join", {
  "enter": "장량의 벗으로서, 차마 칼을 들기 어렵구려.",
  "fall": "이만하면 되었소. 칼을 거두시오.",
  "join": "장량이 있는 곳이라면, 믿고 가겠소.",
  "refuse": "조카를 두고 어찌 떠나겠소."}),
 "chenping": ("A handsome Korean man in his thirties, smooth cool low tenor, witty and enigmatic schemer", "join", {
  "join": "쓸 만하면 쓰시고, 아니면 받은 금은 그대로이니, 돌려 드리고 떠나겠습니다.",
  "refuse": "아직은 제 값을 모르시는 듯합니다.",
  "ok": "금 몇 근이면, 적의 사이가 벌어집니다."}),
 "fanmu": ("A Korean man in his forties, bold rustic hearty voice, mountain tribal chief", "join", {
  "join": "파의 용사들은 춤추며 싸운다. 북을 쳐라!",
  "refuse": "산 사람에게 평지 싸움이 무슨 소용인가.",
  "ok": "용사들을 부르지!"}),
 "libi": ("A Korean man in his forties, calm weathered low voice, seasoned horseman", "join", {
  "join": "말 위의 일이라면, 저와 낙갑에게 맡기십시오.",
  "refuse": "저는 진나라 사람입니다. 병사들이 따르겠습니까.",
  "ok": "기병을 모으겠습니다."}),
 "luojia": ("A Korean man in his mid thirties, cheerful hearty bright voice, easygoing cavalryman", "join", {
  "join": "이필이 가면 저도 갑니다. 그게 우리 둘이죠!",
  "refuse": "이필이 안 가면, 저도 안 갑니다!",
  "ok": "좋소, 달려 봅시다!"}),
 "shentujia": ("A Korean man in his thirties, stiff strong straightforward voice, incorruptible soldier", "join", {
  "join": "쇠뇌 하나는 자신 있습니다. 대신 굽은 일은 시키지 마십시오.",
  "refuse": "바르지 않은 사람 밑에는 서지 않습니다.",
  "ok": "쇠뇌를 당기겠습니다."}),
 "lujia": ("A Korean man in his forties, eloquent clear melodious voice, charming envoy and scholar", "join", {
  "join": "말 위에서 천하를 얻어도, 말 위에서 다스릴 수는 없지요.",
  "refuse": "제 글을 들어 주실 귀가, 아직 없으신 듯하군요.",
  "ok": "말로 끝낼 수 있는 일이지요.",
  "recruit": "이기는 쪽에 서는 것도 지혜입니다. 한으로 오시지요."}),
 "wangling": ("A Korean man in his fifties, hearty rough big-brother voice, generous local strongman", "join", {
  "join": "유방이 내 아우뻘이었는데, 이제 왕이라 불러야겠군!",
  "refuse": "젊어서 내 밑에 있던 사람일세. 아직은 어렵네.",
  "ok": "내 사람들을 데려가지."}),
 "shusuntong": ("A Korean man in his fifties, elegant smooth measured voice, adaptable court scholar", "join", {
  "join": "예와 법은, 때에 맞추어 새로 짜는 것입니다.",
  "refuse": "지금은 글 읽는 사람이 나설 때가 아닙니다.",
  "ok": "예에 맞게 처리하겠습니다."}),
 "zhanger": ("A Korean man in his late fifties, dignified mellow old-noble voice with a trace of bitterness", "join", {
  "join": "저를 받아 주신다면, 조와 연의 일은 제가 압니다.",
  "refuse": "지금은 누구도 믿을 수 없소.",
  "ok": "조나라 길은, 눈감고도 압니다."}),
 "chenyu": ("A Korean man in his forties, lofty cultured arrogant voice, idealistic scholar-general", "enter", {
  "enter": "의로운 군대는 속임수를 쓰지 않는다. 정정당당히 부숴 주마!",
  "sally": "한신이 달아난다! 진을 비우고 쫓아라!",
  "fall": "내 진에, 붉은 깃발이?"}),
 "yuji": ("A Korean woman in her twenties, clear graceful gentle alto voice, sad and brave", "hello", {
  "hello": "대왕, 이 춤이 끝나거든, 부디 달리십시오."}),
 "foe_a": ("A Korean soldier in his thirties, rough shouting voice, enemy field officer", "enter", {
  "enter": "물러서지 마라! 여기서 막는다!",
  "taunt": "한신의 목을 가져오라!",
  "fall": "분하다!"}),
 "foe_b": ("A Korean man in his forties, deep hoarse menacing voice, enemy field officer", "enter", {
  "enter": "한나라 졸개가 감히!",
  "taunt": "겁먹지 마라! 밀어붙여라!",
  "fall": "이럴 수가!"}),
}


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = {cid: {"sig": sig, "lines": lines} for cid, (desc, sig, lines) in V.items()}
    with open(os.path.join(root, "data", "voices.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    n = sum(len(v[2]) for v in V.values())
    syl = sum(sum(0xAC00 <= ord(c) <= 0xD7A3 for c in t) for v in V.values() for t in v[2].values())
    print("사람 %d · 대사 %d · 글자 %d · 어림 %.0f초" % (len(V), n, syl, syl / 5.0))


if __name__ == "__main__":
    main()
