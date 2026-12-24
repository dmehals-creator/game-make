"""인물 목소리의 주문표(VOICE)와 대사(V). 실행하면 data/voices.json(게임이 읽는 대사 글)을 만든다.

- 목소리는 모두 글로만 설명해 새로 만든 것이다. 실제 사람(배우·성우·유명인)의 목소리를 흉내 내지 않는다.
- 대사는 새로 쓴 것. 『사기』·『한서』에 나오는 말은 원전에서 직접 옮겨 짧게 다듬었다(다른 작품의 문장을 쓰지 않는다).
- 대사 이름: hello 인사(명부) · join 합류 · refuse 거절 · ok 명령 대답 · recruit 설득하러 갔을 때(recruit_friend 벗에게) · join2·refuse2 벗이 아닌 사람이 왔을 때 · enter 적장 등장 · fall 적장 쓰러짐
  · betray 배신 · ev_<사건> 사건 장면 · b_* 싸움터의 한신 · news_* 소하의 보고 · guide_* 첫 달 길잡이 · skill 함께 나간 동료의 필살기
  · p_* 서장(한신의 젊은 날, src/story/prologue.gd) · spy 첩자를 잡았을 때 · meet 기연에서 만난 사람의 첫마디
  · o_* 부대가 무너지거나 무너뜨렸을 때 · c_* 적장의 작전을 읽었을 때 · s_* 비책 · m_* 적장이 작전을 시작할 때(이름난 적장이 아니면 foe_a·foe_b)
- sig: 목소리를 고를 때 쓰는 대표 대사(이 녹음을 본으로 삼아 나머지를 같은 목소리로 만든다).
"""
import json, os, re

# 목소리 주문표: (나이, 높낮이, 소리결, 빠르기, 감정, 성격, 바라는 높낮이 Hz(가운데값의 범위))
VOICE = {
 "liubang": ("In his early fifties", "Mid-low male baritone", "Warm, husky, slightly worn", "Relaxed and unhurried", "Easygoing with sly humor", "Charismatic village boss who became a king", (105, 165)),
 "xiaohe": ("In his fifties", "Mid-low male pitch, even", "Clean, dry, dignified", "Measured and precise", "Calm and sincere", "Dependable chief minister", (100, 150)),
 "zhangliang": ("In his forties", "Mid male pitch, gentle", "Soft, refined, airy", "Slow and thoughtful", "Serene, faintly smiling", "Brilliant soft-spoken strategist", (110, 170)),
 "fankuai": ("In his forties", "Very low male bass pitch, stays low", "Thick, rough, gravelly, resonant chest voice of a huge burly man", "Unhurried", "Hearty, good-humored, relaxed", "Simple, fearless, warm-hearted warrior", (85, 160)),
 "xiahouying": ("In his forties", "Low-mid male baritone, stays low", "Warm, clear, steady chest voice", "Brisk", "Friendly, calm and reassuring", "Reliable charioteer", (110, 165)),
 "caoshen": ("In his late forties", "Low male pitch", "Firm, battle-hardened, slightly rough", "Moderate", "Confident", "Veteran general who climbs the wall first", (95, 145)),
 "zhoubo": ("About fifty", "Very low male bass pitch, flat", "Heavy, thick, dull", "Slow", "Blunt and unemotional", "Taciturn, stubborn, honest general", (78, 125)),
 "guanying": ("About thirty", "Mid male pitch", "Bright, clean, slightly sharp", "Quick", "Cool, proud and self-assured", "Dashing cavalry officer", (130, 195)),
 "lishang": ("In his mid forties", "Low-mid male pitch", "Husky, sturdy", "Moderate", "Frank", "Practical militia captain", (98, 150)),
 "liyiji": ("Over sixty, elderly", "Mid male pitch with playful rises", "Raspy, thin, weathered elderly voice", "Theatrical, with drawn-out syllables", "Tipsy and amused", "Eccentric old scholar", (120, 230)),
 "luwan": ("In his fifties", "Mid male pitch", "Light, slightly nasal, amiable", "Chatty, slightly quick", "Cheerful", "Loyal childhood friend", (120, 185)),
 "jixin": ("In his late forties", "Low male pitch", "Plain, honest, warm", "Slow and solemn", "Resolute, calm, devoted", "Loyal officer ready to give his life", (92, 140)),
 "hanxin": ("Young adult, late twenties", "Low male baritone, steady", "Clean, cool, slightly husky", "Moderate and precise", "Calm confidence with a hint of ambition", "Brilliant, proud young general", (108, 162)),
 "zhanghan": ("In his fifties", "Very low male bass pitch", "Deep, grave, worn", "Slow and heavy", "Weary dignity and sorrow", "The last great general of a fallen empire", (75, 125)),
 "zhangping": ("In his late thirties", "Mid-low male pitch, stays low", "Rough, tense, husky", "Quick", "Restrained anger", "Stubborn younger brother", (105, 185)),
 "zhaoben": ("In his forties", "Mid male pitch", "Harsh, dry, nasal", "Drawling", "Sneering", "Haughty officer", (115, 180)),
 "neishibao": ("In his fifties", "Mid male pitch, flat", "Dry, thin, formal", "Even and careful", "Anxious but dutiful", "Conscientious old magistrate", (105, 165)),
 "simaxin": ("In his fifties", "Mid-low male pitch, gliding", "Smooth, oily, soft", "Slow and sly", "Polite but insincere", "Calculating turncoat", (100, 165)),
 "dongyi": ("In his forties", "Low male pitch, stays low", "Gruff, hoarse, thick", "Slow, a little uneven", "Uneasy, grumbling under his breath", "Rough opportunist", (90, 155)),
 "shenyang": ("About forty", "Mid male pitch", "Polished, silky", "Smooth and flowing", "Smiling, courteous", "Merchant-like nobleman", (108, 170)),
 "weibao": ("Around forty", "Mid male tenor", "Thin, aristocratic, slightly nasal", "Moderate", "Vain and touchy", "Fickle prince", (130, 205)),
 "baizhi": ("About twenty, youthful", "Mid young male pitch", "Bright, clear, boyish", "Quick", "Cocky, smirking", "Overconfident young commander", (145, 230)),
 "fengjing": ("In his thirties", "Low-mid male pitch", "Crisp, lean, composed", "Brisk", "Disciplined", "Cavalry officer", (102, 155)),
 "xiangyu": ("About thirty-five", "Very low, dark male bass pitch, stays low", "Massive, powerful, resonant chest voice with a dark metallic edge", "Slow and weighty, with proud pauses", "Proud, cold, quietly threatening", "Invincible warlord king", (88, 165)),
 "fanzeng": ("Over seventy, elderly", "Low male pitch", "Creaky, dry, aged but sharp", "Slow, with stern pauses", "Stern and piercing", "Shrewd old master strategist", (85, 165)),
 "longju": ("In his late thirties", "Very low male bass pitch, flat, stays low", "Thick, heavy, gravelly chest voice", "Slow and deliberate", "Calm contempt", "Fearless veteran warrior", (85, 175)),
 "zhonglimei": ("In his late thirties", "Low male baritone", "Quiet, dark, velvety", "Slow", "Grim and melancholic", "Honest warrior, a friend on the other side", (82, 135)),
 "jibu": ("In his forties", "Low-mid male pitch", "Upright, resonant, clear", "Steady", "Solemn", "Man of his word", (95, 145)),
 "xiangbo": ("In his fifties", "Mid male pitch", "Gentle, soft, breathy", "Hesitant", "Kind and uneasy", "Genial old nobleman", (108, 175)),
 "chenping": ("In his thirties", "Mid male tenor, relaxed", "Smooth, cool, elegant", "Unhurried", "Witty, faintly amused", "Handsome enigmatic schemer", (110, 170)),
 "fanmu": ("In his forties", "Low male baritone, stays low", "Rustic, husky, open chest voice", "Unhurried", "Bold, warm, quietly amused", "Mountain tribal chief", (105, 185)),
 "libi": ("In his forties", "Low male pitch", "Weathered, calm, gravelly", "Slow", "Quietly confident", "Seasoned horseman", (85, 135)),
 "luojia": ("In his mid thirties", "Mid-low male pitch", "Hearty, warm, round", "Relaxed", "Cheerful and friendly, smiling", "Easygoing cavalryman", (120, 195)),
 "shentujia": ("In his thirties", "Low-mid male pitch", "Stiff, strong, straight", "Even", "Serious", "Incorruptible soldier", (98, 155)),
 "lujia": ("In his late thirties", "Mid-low male pitch, melodious", "Clear, rounded, pleasant", "Fluent, flowing", "Charming and persuasive", "Eloquent envoy and scholar", (110, 175)),
 "wangling": ("In his fifties", "Low male pitch, flat, stays low", "Thick, warm, slightly rough chest voice", "Slow and relaxed", "Calm, kind and confident", "Respected elder of a small town", (90, 162)),
 "shusuntong": ("In his fifties", "Mid-low male pitch", "Elegant, smooth, polished", "Measured and ceremonious", "Composed, slightly smiling", "Adaptable court scholar", (98, 155)),
 "zhanger": ("In his late fifties", "Low male pitch", "Mellow, noble, slightly hoarse", "Slow", "Dignified with a trace of bitterness", "Old gentleman betrayed by a friend", (85, 140)),
 "chenyu": ("In his forties", "Mid male pitch", "Cultured, stiff, ringing", "Measured", "Lofty and disdainful", "Idealistic scholar-general", (110, 175)),
 "yuji": ("In her twenties, female", "Mid alto female pitch", "Clear, graceful, tender", "Slow", "Sad and brave", "Sword dancer and devoted companion", (180, 260)),
 "piaomu": ("Over sixty-five, elderly", "Mid-low female pitch", "Weathered, warm, slightly husky elderly voice", "Unhurried", "Gruff but kind, mildly scolding", "Poor washerwoman by the river with a generous heart", (140, 240)),
 "tuzhong": ("In his early twenties", "Low-mid male pitch, stays low", "Rough, slightly nasal, cocky", "Drawling", "Mocking and amused", "Street tough from the butchers' market", (105, 195)),
 "foe_a": ("In his thirties", "Low-mid male pitch, stays low", "Rough, hard, husky", "Quick", "Stern, cold, commanding", "Enemy field officer", (105, 200)),
 "foe_b": ("In his forties", "Very low male bass pitch", "Deep, hoarse, menacing", "Slow", "Cold, quietly threatening", "Enemy field officer", (90, 185)),
}
INSTRUCT = ("gender: {g}. age: {0}. pitch: {1}. texture: {2}. speed: {3}. volume: Moderate and steady, a composed speaking voice, never shouting. emotion: {4}. personality: {5}. "
            "accent: Native Korean, standard Seoul pronunciation, clear articulation. style: Professional voice actor performing in a Korean historical drama.")


def instruct(cid: str, extra: str = "") -> str:
    v = VOICE[cid]
    return INSTRUCT.format(*v[:6], g="Female" if cid in ("yuji", "piaomu") else "Male") + ((" " + extra) if extra else "")


V = {
 "liubang": ("hello", {
  "hello": "하하하! 이리 와 앉게. 술은 내가 사지!",
  "ok": "좋아! 내가 직접 나서지!",
  "recruit": "이보게… 자네만 있어 주면, 내 참 든든하겠네. 나와, 함께 가세!",
  "recruit2": "자, 내 술 한 잔 받게! 그리고… 천하를 같이 얻어 보세.",
  "ev_emperor_yi": "의제께서… 강 위에서, 돌아가셨다고…? 허어… 그리 가실 분이, 아니거늘.",
  "ev_defeat_nanzheng": "허허… 아직 끝난 게 아닐세. 산이 있으면, 다시 넘으면 되지!"}),
 "xiaohe": ("hello", {
  "spy": "전하, 첩자를 잡았습니다! 어찌하시겠습니까?",
  "hello": "허허… 살림은 이 늙은이가 맡겠습니다. 왕께서는, 앞만 보십시오.",
  "ok": "예, 전하. 곧, 시행하겠습니다.",
  "recruit": "한왕께서는, 사람을 알아보십니다. 부디… 함께해 주십시오!",
  "p_grain": "허어… 이만한 사람에게, 쌀섬이나 세게 하고 있었다니.",
  "news": "전하, 이번 달 소식입니다.",
  "news_harvest": "허허, 허허허… 가을걷이가 끝났습니다. 전하, 곳간이, 든든합니다!",
  "news_bad": "전하… 좋지 않은 소식이, 있습니다. 허어…",
  "guide_city": "땅을 누르시면 그 도시로 내려갑니다. 남정부터 보시지요.",
  "guide_build": "빈 터에 시설을 지으십시오. 지은 만큼 도시가 자랍니다.",
  "guide_month": "하실 일을 마치셨으면, 달을 넘기십시오.",
  "guide_people": "아직 만나지 못한 인재가 많습니다. 명부를 살펴보십시오.",
  "ev_homesick": "병사들이 고향 노래를 부르며, 밤마다 달아납니다. 대장군을 세워, 기강을 잡으셔야 합니다.",
  "ev_hanxin_flees": "전하! 한신 같은 사람은, 나라 안에 둘도 없는 선비입니다! 천하를 다투시려면, 한신이 있어야 합니다. 제가… 직접, 쫓아가겠습니다!",
  "ev_dengtan": "대장을 세우는 일을, 아이 부르듯 하십니까! 단을 쌓고, 예를 갖추셔야 합니다!"}),
 "zhangliang": ("join", {
  "spy": "쥐가 한 마리 들었군요. 잘 쓰면, 고양이보다 낫습니다.",
  "join": "이제부터 제 꾀는 모두 왕의 것입니다.",
  "ok": "꾀는 이미 서 있습니다.",
  "recruit": "천하의 형세는 이미 기울었습니다. 한으로 오시지요.",
  "ev_plank": "왕께서는 어찌 지나온 잔도를 불태워 끊지 않으십니까. 동쪽으로 돌아갈 뜻이 없음을 보이시면, 항왕의 마음이 놓일 것입니다.",
  "ev_zhangliang_letter": "한왕은 관중만 얻으면 멈출 뿐, 감히 동쪽으로 오지 못합니다.",
  "ev_chu_turns_back": "제나라가 다시 일어났습니다. 항왕은, 돌아설 수밖에 없습니다."}),
 "fankuai": ("hello", {
  "spy": "하하, 수상한 놈을 잡았소! 한 대 치니, 다 불더이다!",
  "hello": "고기와 술만 있으면, 천 명도 두렵지 않소!",
  "ok": "맡겨만 주시오!",
  "recruit": "나는 말재주가 없소. 술이나 한잔 하고, 함께 갑시다."}),
 "xiahouying": ("hello", {
  "hello": "제 수레에 타십시오. 어디든 모시겠습니다.",
  "ok": "바로 달려가겠습니다!",
  "p_spare": "멈춰라! 말이 예사롭지 않구나. 그 사람을 풀어 주어라!",
  "recruit": "저도 맨몸으로 따라나선 사람입니다. 후회는 없었습니다.",
  "ev_weibao_joins": "위표는 이익을 따라 움직이는 사람입니다. 우리가 지면, 가장 먼저 돌아설 것입니다."}),
 "caoshen": ("hello", {
  "hello": "제 몸의 흉터가, 제가 오른 성벽의 수입니다!",
  "ok": "성벽 위에, 먼저 오르겠습니다!",
  "recruit": "나는 몸으로 싸워 온 사람이오. 한왕은, 그 공을 잊지 않소."}),
 "zhoubo": ("hello", {
  "hello": "말은 서툴지만, 맡은 자리는 지킵니다.",
  "ok": "알겠소.",
  "ev_chenping_comes": "진평은 장수들에게 금을 받은 자입니다. 믿을 수 없습니다!",
  "recruit": "길게 말하지 않겠소. 같이 싸웁시다."}),
 "guanying": ("hello", {
  "hello": "비단을 팔던 손으로, 이제 적진을 가릅니다!",
  "ok": "말을 준비하라!",
  "recruit": "비단 팔던 나도 장수가 됐소. 여기서는, 솜씨만 보면 되오."}),
 "lishang": ("hello", {
  "hello": "사천 명을 이끌고 왔습니다. 헛되이 쓰지 않겠습니다.",
  "ok": "제 사람들을 데려가겠습니다.",
  "recruit": "사천 명을 이끌고, 제 발로 찾아온 곳입니다. 믿어 보시지요."}),
 "liyiji": ("hello", {
  "spy": "허허, 이 품에서 재미난 편지가 나왔구먼!",
  "hello": "허허, 이 늙은이를 미친 서생이라 부르던가? 세 치 혀로, 성을 얻어 주지!",
  "ok": "혀가 근질근질하던 참이오!",
  "recruit": "좋은 새는, 나무를 가려 앉는 법! 썩은 가지에, 앉아 있을 셈인가?",
  "ev_surrender_offer": "받아들이시면 피를 흘리지 않고 두 땅을 얻습니다. 다만 저들은, 바람 따라 눕는 풀입니다.",
  "ev_henan_submits": "허허, 하남왕이 낙양을 들고 찾아왔습니다! 받으시렵니까?"}),
 "luwan": ("hello", {
  "hello": "하하, 한마을에서 한날에 태어났소! 형님 일이 곧 내 일이오.",
  "ok": "형님 일이라면 해야지!",
  "recruit": "내가 한왕과 한날에 태어났소. 사람 하나는, 내가 보증하오!"}),
 "jixin": ("hello", {
  "hello": "왕을 위해서라면, 이 목숨, 아깝지 않습니다!",
  "ok": "목숨을 걸고 하겠습니다.",
  "recruit": "목숨을 걸어도 아깝지 않은 분이오. 함께 지켜 주시오."}),
 "hanxin": ("hello", {
  "hello": "군사는 많을수록 좋습니다. 얼마든지, 맡겨 주십시오.",
  "ok": "이미 이긴 싸움입니다.",
  "join": "저를 대장으로 쓰시겠다면… 천하를, 드리겠습니다!",
  "ev_hanzhong_dui": "항왕이 성내어 소리치면, 천 사람이 엎드립니다! 하지만 어진 장수에게, 일을 맡기지 못합니다. 이는 필부의 용기입니다. 격문 한 장이면, 삼진을 평정할 수 있습니다!",
  "ev_victory": "관중이, 한의 것이 되었습니다. 이제… 동쪽입니다.",
  "b_start_jx": "물을 등졌다! 이제, 물러설 곳은 없다! 죽기로 싸워라!",
  "b_start": "대열을 갖춰라! 한 번에, 무너뜨린다!",
  "b_start_defend": "한 걸음도 내주지 마라! 여기서 막는다!",
  "b_start_siege": "성문을 연다! 나를 따르라!",
  "b_start_ambush": "소리 없이, 다가가라… 지금이다!",
  "b_ult": "배수, 일격!",
  "b_ult2": "물러설 곳은, 없다!",
  "b_charge": "돌격하라!",
  "b_hold": "물러서지 마라! 지켜라!",
  "b_volley": "쇠뇌, 쏘아라!",
  "b_signal": "지금이다, 신호를 올려라!",
  "b_flags": "보아라! 조의 진은 이미 우리 것이다!",
  "b_chase": "적이 무너진다. 쫓아라!",
  "b_duel": "그대가 대장인가! 오라!",
  "b_felled": "적장을 베었다!",
  "b_low": "크윽… 아직이다. 여기서, 끝나지 않는다!",
  "o_break": "저쪽이 무너졌다! 그 틈으로 밀어라!",
  "b_flank": "옆이 비었다. 돌아 쳐라!",
  "o_lost": "대열이 깨졌다! 깃발 아래로 모여라!",
  "o_follow": "나를 따르라! 내가 앞장선다!",
  "c_flank": "옆을 노리는구나! 창을 돌려세워라!",
  "c_hill": "언덕을 내주지 마라! 먼저 올라가라!",
  "c_hunt": "하! 나를 잡겠다고? 와 보아라!",
  "c_assault": "한꺼번에 온다! 창을 세우고, 버텨라!",
  "c_feint": "쫓지 마라! 저건, 꾀다.",
  "s_feint": "물러나는 척하라. 저들이 쫓아 나올 것이다.",
  "s_feint2": "지금이다! 돌아서서 쳐라!",
  "s_ambush": "복병, 일어나라!",
  "s_fire": "불화살을 메겨라! 쏘아라!",
  "s_decoy": "깃발을 올리고, 북을 쳐라! 만 명이 온 것처럼!",
  "spy": "첩자로군. 살려 두면, 쓸 데가 있다.",
  "b_win_jx": "오늘… 조를 깨뜨렸다. 모여서, 밥을 먹자!",
  "b_win": "우리가 이겼다! 백성은 건드리지 마라.",
  "b_lose": "분하다…! 물러나라!",
  "p_river": "하아… 회음 강가에서, 나는… 늘, 배가 고팠다. 빨래하던 노파가… 수십 일이나, 제 밥을… 덜어 주었지.",
  "p_vow": "언젠가… 언젠가 반드시, 크게 갚겠습니다!",
  "p_kneel": "나는 그를… 오래 바라보았다. 그리고… 엎드렸다.",
  "p_spear": "항우의 막사 앞에서, 창을 들고 섰다. 계책을 몇 번이고 올렸지만… 하아, 그는 듣지 않았다.",
  "p_block": "한왕을 따라왔으나, 군법에 걸렸다. 앞의 열세 사람이 베이고… 내 차례였다.",
  "p_cry": "한왕은 천하를 얻을 뜻이 없소? 어찌하여 장사를 벤단 말이오!",
  "p_lamp": "소하만은… 내 말을, 밤이 새도록 들어 주었다.",
  "p_end": "한왕 원년 봄, 한중. 나는 아직, 쌀섬을 세는 벼슬아치다. 아직은.",
  "recruit": "나도 알아보는 이 없이 떠돌던 사람이오. 이곳은, 다르오.",
  "recruit_friend": "종리매, 나일세! 함께 마시던 술이, 아직 남았네. 이리 오게."}),
 "piaomu": ("p_rice", {
  "p_rice": "갚기는! 제 입 하나 못 챙기는 사내가, 딱해서 준 게야!"}),
 "tuzhong": ("p_dare", {
  "p_dare": "하하! 칼은 찼어도, 속은 겁쟁이지? 찌를 배짱이 없거든, 내 가랑이 밑으로 기어가 봐라!"}),
 "zhanghan": ("enter", {
  "m_flank": "기병을 돌려라! 저들의 허리가 길다.",
  "m_assault": "진의 북을 울려라! 모두 나아가라!",
  "m_sprung": "깊이 들어왔구나. 문을, 닫아라!",
  "enter": "진의 마지막 장수가 여기 있다! 넘어와 보아라!",
  "fall": "크윽… 진이 무너지던 날, 나도 함께 죽었어야 했다.",
  "join": "하아… 한 번 무너진 장수요. 그래도, 쓰겠다면… 이 늙은 칼을, 다시 들겠소!",
  "refuse": "허허… 두 번 무릎 꿇을 수는 없소. 베시오!",
  "recruit": "하아… 망한 나라를, 붙들어 본 사람이 말하오. 놓을 때를… 아시오."}),
 "zhangping": ("enter", {
  "m_flank": "옆으로 돌아라! 형님 땅에서 몰아내라!",
  "m_assault": "다 같이 밀어라! 한 놈도 남기지 마라!",
  "m_sprung": "하하, 걸렸구나! 쳐라!",
  "enter": "형님의 땅이다! 한 발짝도 못 들어온다!",
  "fall": "형님… 면목이, 없습니다.",
  "join": "형님을 해치지 않는다면, 따르겠소.",
  "refuse": "형님을 두고 어딜 가란 말이냐!",
  "recruit": "나도 칼을 내려놓았소. 해 보니, 부끄럽지 않더이다."}),
 "zhaoben": ("enter", {
  "m_flank": "옆이 비었군. 돌아서 쳐라.",
  "m_assault": "산골 군대다. 그대로 밟아 버려라!",
  "m_sprung": "하하, 그럴 줄 알았지! 에워싸라!",
  "enter": "산골 군대가 제법 멀리 왔구나. 돌려보내 주마!",
  "fall": "말도 안 된다! 언제, 산을 넘어왔단 말이냐!",
  "join": "진도 옹도 나를 버렸소. 한은 다르겠지.",
  "refuse": "아직 옹왕께 진 빚이 남았소.",
  "recruit": "자존심이 밥 먹여 주던가? 잠자코 따라오시오."}),
 "neishibao": ("enter", {
  "enter": "함양은 진의 도읍이다! 도적에게는, 열지 않는다!",
  "fall": "아아… 성문을, 지키지 못했구나.",
  "join": "함양 백성을 다치게 하지 마시오. 그러면 따르겠소.",
  "refuse": "나는 함양을 맡은 관리요. 돌아가시오.",
  "recruit": "백성을 생각하시오. 싸움을 끝낼 쪽은, 한이오."}),
 "simaxin": ("join", {
  "m_flank": "조용히 옆으로 도시오. 조용히.",
  "m_assault": "모두 나아가시오! 어서, 어서!",
  "m_sprung": "허허, 따라오실 줄 알았지요.",
  "enter": "꼭 이래야 하겠소? 말로 풀 수도 있을 것을.",
  "fall": "잠깐, 잠깐! 항복하겠소!",
  "join": "현명한 사람은 때를 알지요. 한왕을 모시겠소.",
  "refuse": "글쎄… 값이 좀, 맞지 않는구려.",
  "betray": "허허, 원망은 마시오. 바람이, 바뀌었을 뿐이오.",
  "recruit": "갈아탈 때를 아는 것도 재주라오. 지금이, 그때지요."}),
 "dongyi": ("enter", {
  "m_flank": "옆으로 돌아라! 빨리빨리 움직여!",
  "m_assault": "에라, 모두 달려들어라!",
  "m_sprung": "하하, 속았지? 이제 쳐라!",
  "enter": "고노의 활을 맛보아라! 한 놈도 들이지 마라!",
  "fall": "크윽… 또, 지는 쪽에 섰단 말인가.",
  "join": "한 번 더 깃발을 바꾸지. 이번이 마지막이오.",
  "refuse": "항왕이 알면 내 목이 날아가오. 안 되오!",
  "betray": "초가 이길 것 같소. 먼저 가겠소.",
  "recruit": "길게 볼 것 없소. 이기는 쪽이 여기요."}),
 "shenyang": ("join", {
  "enter": "낙양은 장사하는 도시요. 칼은 넣어 두시오!",
  "fall": "아이고… 낙양의 재물은, 건드리지 마시오!",
  "join": "낙양과 함께, 저도 한에 맡기겠습니다.",
  "refuse": "하남왕 자리를 내놓으라는 말씀이오? 허허.",
  "recruit": "손해 볼 거래는 아닙니다. 제가 먼저 해 보았으니까요."}),
 "weibao": ("join", {
  "enter": "위나라 왕족의 칼을 받아라!",
  "fall": "분하다! 점쟁이 말이 틀렸단 말이냐!",
  "join": "천하가 한쪽으로 기우니, 위도 함께 가겠소.",
  "refuse": "한왕은 사람을 종처럼 꾸짖는다지? 그런 자는 싫소.",
  "betray": "형세가 바뀌었소. 나는 위로 돌아가겠소.",
  "recruit": "왕이었던 나도 이리로 왔소. 그대가 망설일 까닭이 있소?"}),
 "baizhi": ("enter", {
  "enter": "하! 한신이 별거냐! 내가 상대해 주마!",
  "fall": "흑… 젖내 난다더니, 정말, 그랬구나.",
  "join": "부끄럽지만, 제대로 배우고 싶습니다.",
  "refuse": "젖내 난다고 놀린 왕을 섬기라고? 싫소!",
  "recruit": "저 같은 인재도 여기 있는데, 더 볼 게 있습니까?"}),
 "fengjing": ("join", {
  "enter": "기병, 앞으로! 단숨에 밟아 버려라!",
  "fall": "아아… 말이, 더는 달리지 못하는구나.",
  "join": "아버지는 진의 장수였습니다. 저는 한의 기병이 되겠습니다.",
  "refuse": "주인을 바꾸는 말은 없소.",
  "recruit": "군율이 바로 선 군대입니다. 마음에 드실 겁니다."}),
 "xiangyu": ("enter", {
  "m_flank": "옆을, 찢어라!",
  "m_assault": "모두 나를 따르라! 하나도 남기지 마라!",
  "m_sprung": "하하하! 제 발로 들어왔구나!",
  "enter": "크하하하! 내가 서초패왕, 항우다! 덤빌 자는… 앞으로 나오라!",
  "fall": "크윽… 하늘이, 하늘이 나를 버렸을 뿐! 내가 진 것이, 아니다!",
  "hello": "힘은 산을 뽑고, 기개는 세상을 덮는다!",
  "ev_chu_invasion": "유방, 이 시골뜨기가 감히! 내 앞에 무릎 꿇어라!",
  "join": "하하… 좋다. 천하를 다투던 이 손을, 한번 빌려 주마!",
  "refuse": "유방 밑에 서느니, 이 목을 가져가라!",
  "recruit": "나 항우가, 직접 왔다. 그래도… 망설이겠느냐?"}),
 "fanzeng": ("ev_chu_warning", {
  "spy": "클클, 젊은 첩자로다. 눈빛만 보아도 알겠어.",
  "ev_chu_warning": "대왕… 한왕을 그대로 두면, 천하를… 잃습니다. 서쪽을… 부디, 서쪽을 살피십시오…",
  "enter": "허허, 내 일흔 해 꾀를, 넘어 보거라!",
  "fall": "아아… 어린 왕과는, 큰일을 꾀할 수 없구나.",
  "join": "하아… 항왕은, 끝내 듣지 않았네. 자네들은… 늙은이 말을, 듣겠나?",
  "refuse": "늙은 뼈를 묻을 곳은 초뿐이네. 더 말하지 말게.",
  "recruit": "허허, 이 늙은이가, 사람 보는 눈은 있네. 어서 오게!"}),
 "longju": ("enter", {
  "m_flank": "옆구리를 물어뜯어라!",
  "m_assault": "겁쟁이 군대다! 모두 밟아라!",
  "m_sprung": "으하하! 걸려들었다!",
  "enter": "하하! 한신? 가랑이 밑을 긴 겁쟁이 아니냐!",
  "fall": "크윽… 겁쟁이에게, 내가 졌다고?",
  "join": "패왕을 이긴 주인이라면, 한번 모셔 보지.",
  "refuse": "패왕의 장수는 항복하지 않는다!",
  "recruit": "나를 이긴 자들이다. 약한 주인 밑에, 더 있을 셈이냐?"}),
 "zhonglimei": ("enter", {
  "m_flank": "기병, 소리 없이 옆으로.",
  "m_assault": "모두 나아간다. 흔들리지 마라.",
  "m_sprung": "미안하네. 이것도 싸움일세.",
  "enter": "한신, 벗으로 마시던 술은 잊겠네. 오게.",
  "fall": "하아… 자네라면, 져도 부끄럽지 않군.",
  "join": "자네가 부르니 가겠네. 벗을 믿어 보지.",
  "refuse": "벗은 벗이고, 주인은 주인일세.",
  "join2": "패왕은 끝내 나를 의심했소. 이제, 이쪽에서 창을 들겠소.",
  "refuse2": "나는 초의 장수요. 헛걸음하셨소.",
  "recruit": "패왕을 떠난 나도 여기 있소. 그대도, 그만 내려놓으시오."}),
 "jibu": ("join", {
  "enter": "지키겠다 했으니, 목이 떨어져도 지킨다.",
  "fall": "아아… 약속을, 끝까지 지키지 못했구나.",
  "join": "좋소. 내 한 번 승낙은, 황금 백 근보다 무겁소.",
  "refuse": "이미 항왕께 약속한 몸이오.",
  "recruit": "내 말 한마디는 황금 백 근이오. 걸고 말하리다. 오시오."}),
 "xiangbo": ("join", {
  "enter": "장량의 벗으로서, 차마 칼을 들기 어렵구려.",
  "fall": "허어… 이만하면 되었소. 칼을 거두시오.",
  "join": "장량이 있는 곳이라면, 믿고 가겠소.",
  "refuse": "조카를 두고 어찌 떠나겠소.",
  "recruit": "나도 오래전부터 이쪽에 마음을 두었소. 편히, 오시구려."}),
 "chenping": ("join", {
  "spy": "첩자입니다. 베지 마십시오. 아까운 물건입니다.",
  "join": "쓸 만하면 쓰시고, 아니면 받은 금은 그대로이니, 돌려 드리고 떠나겠습니다.",
  "refuse": "아직은 제 값을 모르시는 듯합니다.",
  "ok": "금 몇 근이면, 적의 사이가 벌어집니다.",
  "recruit": "저도 주인을 두 번 바꿨지요. 이번엔, 제대로 골랐습니다."}),
 "fanmu": ("join", {
  "join": "하하! 파의 용사들은, 춤추며 싸운다! 북을 쳐라!",
  "refuse": "산 사람에게 평지 싸움이 무슨 소용인가.",
  "ok": "용사들을 부르지!",
  "recruit": "산사람은 빈말을 하지 않소. 여기, 싸울 맛이 나는 곳이오!"}),
 "libi": ("join", {
  "join": "말 위의 일이라면, 저와 낙갑에게 맡기십시오.",
  "refuse": "저는 진나라 사람입니다. 병사들이 따르겠습니까.",
  "ok": "기병을 모으겠습니다.",
  "recruit": "말을 탈 줄만 알면 됩니다. 어디서 왔는지는, 묻지 않더군요."}),
 "luojia": ("join", {
  "join": "하하, 이필이 가면 저도 갑니다! 그게 우리 둘이죠!",
  "refuse": "이필이 안 가면, 저도 안 갑니다!",
  "ok": "좋소, 달려 봅시다!",
  "recruit": "밥 잘 주고, 말 잘 먹입니다. 그거면 되지 않습니까?"}),
 "shentujia": ("join", {
  "join": "쇠뇌 하나는 자신 있습니다. 대신 굽은 일은 시키지 마십시오.",
  "refuse": "바르지 않은 사람 밑에는 서지 않습니다.",
  "ok": "쇠뇌를 당기겠습니다.",
  "recruit": "저는 쇠뇌나 당기던 졸병이었습니다. 여기서는, 공만 봅니다."}),
 "lujia": ("join", {
  "spy": "말씨가 이 고장 사람이 아니더군요. 첩자였습니다.",
  "join": "말 위에서 천하를 얻어도, 말 위에서 다스릴 수는 없지요.",
  "refuse": "제 글을 들어 주실 귀가, 아직 없으신 듯하군요.",
  "ok": "말로 끝낼 수 있는 일이지요.",
  "recruit": "이기는 쪽에 서는 것도 지혜입니다. 한으로 오시지요."}),
 "wangling": ("join", {
  "join": "하하하! 유방이 내 아우뻘이었는데, 이제 왕이라 불러야겠군!",
  "refuse": "젊어서 내 밑에 있던 사람일세. 아직은 어렵네.",
  "ok": "내 사람들을 데려가지.",
  "recruit": "나도 처음엔 망설였네. 와 보니, 사람 사는 곳이더군."}),
 "shusuntong": ("join", {
  "join": "예와 법은, 때에 맞추어 새로 짜는 것입니다.",
  "refuse": "지금은 글 읽는 사람이 나설 때가 아닙니다.",
  "ok": "예에 맞게 처리하겠습니다.",
  "recruit": "저는 주인을 열 분 가까이 모셔 보았습니다. 그중, 으뜸이십니다."}),
 "zhanger": ("join", {
  "spy": "등에 칼을 품은 자는, 나도 좀 아오. 첩자요.",
  "join": "저를 받아 주신다면, 조와 연의 일은 제가 압니다.",
  "refuse": "지금은 누구도 믿을 수 없소.",
  "ok": "조나라 길은, 눈감고도 압니다.",
  "recruit": "벗에게 배신당해 본 사람이 말하오. 한왕은, 믿어도 되오."}),
 "chenyu": ("enter", {
  "enter": "의로운 군대는, 속임수를 쓰지 않는다! 정정당당히, 부숴 주마!",
  "sally": "한신이 달아난다! 진을 비우고 쫓아라!",
  "fall": "내 진에… 붉은 깃발이…?"}),
 "yuji": ("hello", {
  "hello": "대왕… 이 춤이 끝나거든, 부디, 달리십시오."}),
 "foe_a": ("enter", {
  "m_flank": "기병은 옆을 돌아라! 허리를 끊는다!",
  "m_hill": "저 언덕을 먼저 잡아라!",
  "m_hunt": "한신만 잡으면 된다! 모두 저놈에게!",
  "m_assault": "모두 앞으로! 단번에 짓밟아라!",
  "m_feint": "안 되겠다, 물러나라! 어서!",
  "m_sprung": "걸려들었다! 돌아서서 쳐라!",
  "enter": "물러서지 마라! 여기서 막는다!",
  "taunt": "한신의 목을 가져오라!",
  "fall": "크윽… 분하다!"}),
 "foe_b": ("enter", {
  "m_flank": "옆구리가 비었다. 기병을 보내라.",
  "m_hill": "높은 곳부터 빼앗아라.",
  "m_hunt": "저 장수를 에워싸라. 살려 보내지 마라.",
  "m_assault": "북을 울려라! 모두 나아가라!",
  "m_feint": "물러선다. 대열을 물려라!",
  "m_sprung": "하하하, 어리석은 놈들! 이제 죽여라!",
  "enter": "한나라 졸개가 감히!",
  "taunt": "겁먹지 마라! 밀어붙여라!",
  "fall": "크아악! 이럴 수가!"}),
}


# 싸움터에 함께 나간 동료의 필살기 한마디(이름은 data/skills.json). 『사기』·『한서』의 일화에서.
SKILL = {
 "liubang": "창을 버리는 사람은 살려 준다! 이것이, 내 법이다!",
 "xiaohe": "군량은 끊기지 않습니다! 마음껏 싸우십시오!",
 "zhangliang": "승부는, 장막 안에서 이미 났습니다.",
 "fankuai": "죽음도 피하지 않는 몸이다. 비켜라!",
 "xiahouying": "수레가 간다! 길을 비켜라!",
 "caoshen": "흉터가 일흔이다. 하나 더 보태 봐라!",
 "zhoubo": "활을 당겨라. 하나도 놓치지 마라.",
 "guanying": "바람보다 빠르게! 나를 따르라!",
 "lishang": "사천 형제가 여기 있다! 밀어붙여라!",
 "liyiji": "고양의 술꾼이 왔다! 문을 열어라!",
 "luwan": "한왕과 한날에 난 몸이다! 질 수 없지!",
 "jixin": "한왕은 여기 계신다! 나를 잡아 보아라!",
 "zhanghan": "여산의 죄수들도, 제국을 지켰다! 자… 나아가라!",
 "zhangping": "형님께 배운 칼이다. 받아라!",
 "zhaoben": "진나라 쇠뇌 맛을 잊었느냐! 쏴라!",
 "neishibao": "북을 쳐라! 물러서는 법은 없다!",
 "simaxin": "창을 내리시지요. 목숨은 제가 보장하지요.",
 "dongyi": "에잇, 될 대로 되라! 다 덤벼!",
 "shenyang": "하남의 화살은 값이 비쌉니다. 쏘시지요.",
 "weibao": "위나라 왕의 깃발이다! 고개를 숙여라!",
 "baizhi": "젖내가 난다고? 이 칼맛부터 봐라!",
 "fengjing": "옆구리를 찌른다! 흩어지지 마라!",
 "xiangyu": "힘은 산을 뽑고, 기운은 세상을 덮는다!",
 "fanzeng": "클클… 칼춤은 눈속임이다. 지금이다!",
 "longju": "겁쟁이들은 비켜라! 내가 간다!",
 "zhonglimei": "옛 벗을 위해서다. 비켜라.",
 "jibu": "지키겠다 했으면, 지킨다! 나아가라!",
 "xiangbo": "칼춤이라면 자신 있지. 내 뒤에 서게.",
 "chenping": "서로 의심하게 두면, 알아서 무너지지요.",
 "fanmu": "노래를 불러라! 춤추며 이긴다!",
 "libi": "진의 기병을 보여 주지. 달려라!",
 "luojia": "이필, 왼쪽은 네가 맡아라! 간다!",
 "shentujia": "발로 당긴 쇠뇌다. 막을 수 없다!",
 "lujia": "창을 놓으시오! 살아서 집에 갑시다!",
 "wangling": "유계야, 형이 왔다! 다 비켜라!",
 "shusuntong": "줄을 맞추시오! 북소리 셋에 나아갑니다!",
 "zhanger": "목숨을 나눈 벗도 등을 돌렸다. 나는 다르다!",
}
for _c, _t in SKILL.items():
    V[_c][1]["skill"] = _t

# 협공(동료의 필살기 바로 뒤에 한신의 대기술)의 한마디. 이름은 data/skills.json의 "duo", 근거는 docs/history.md 14절.
DUO = {
 "liubang": "하하! 옷도 벗어 주고, 밥도 나눈 사이 아닌가. 함께 가세!",
 "xiaohe": "달밤에 쫓아가, 붙잡은 보람이 있습니다!",
 "zhangliang": "천 리 밖의 승부가, 지금 정해졌습니다.",
 "fankuai": "대장군! 이 번쾌와, 한 줄에 서 주시겠소!",
 "xiahouying": "그날 살려 두길, 참 잘했습니다. 갑시다!",
 "caoshen": "벽은 내가 오르겠소. 길은 대장군이 여시오!",
 "zhoubo": "말은 필요 없소. 같이 벱시다.",
 "guanying": "나란히 달립시다! 뒤처지면, 두고 갑니다!",
 "lishang": "사천 형제와 대장군이면, 못 뚫을 데가 없소!",
 "zhonglimei": "벗이여, 등 뒤는 내가 맡겠네.",
 "chenping": "꾀가 둘이면, 빠져나갈 구멍이 없지요.",
 "zhanger": "이번에는, 등을 맡길 벗이 있구려!",
}
for _c, _t in DUO.items():
    V[_c][1]["duo"] = _t


# 기연에서 만나는 사람(data/encounters.json): 첫머리 글의 “…” 한마디를 그대로 말한다
def _meets() -> None:
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for m in json.load(open(os.path.join(root, "data", "encounters.json"), encoding="utf-8"))["meets"]:
        V[m["person"]] = ("meet", {"meet": re.search("“(.+?)”", m["text"], re.S).group(1).replace("\n", " ")})


_meets()



def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = {cid: {"sig": sig, "lines": lines} for cid, (sig, lines) in V.items()}
    with open(os.path.join(root, "data", "voices.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    n = sum(len(v[1]) for v in V.values())
    syl = sum(sum(0xAC00 <= ord(c) <= 0xD7A3 for c in t) for v in V.values() for t in v[1].values())
    print("사람 %d · 대사 %d · 글자 %d · 어림 %.0f초" % (len(V), n, syl, syl / 5.0))


if __name__ == "__main__":
    main()
