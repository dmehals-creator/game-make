"""막사의 말: 달이 바뀐 뒤 같은 땅에 있는 두 사람이 주고받는 몇 마디(12/26).

여기 한 곳에 적으면 voices_src.py가 글을(data/voices.json, 게임 자료 data/talks.json), acting.py가 연기 지시를 가져간다.

TALKS: (이름, 조건, [(인물, 글, 영어 지시, 중국어 지시)…]). 대사 이름은 t_<이름>, 한 사람이 두 번 말하면 뒤의 것은 t_<이름>2.
조건: era 시대(없으면 어느 시대나) · after 시작한 뒤 몇 달 · far 멀리 있어도 됨(편지) · foe 아직 적으로 살아 있어야 하는 사람 · no 이 일이 있었던 판에서는 나오지 않음.
두 사람이 모두 우리 편이고 살아 있어야 나온다(src/strategy/talks.gd). 말은 새로 쓴 것이고, 밑에 깔린 일은 『사기』·『한서』에 있다(docs/history.md 24절).
"""

TALKS = [
 ("dog", {}, [
  ("fankuai", "선생은 싸움 전에, 뭘 그리 들여다보시오?", "leaning over a scholar's map, good-natured and curious, rough and warm", "探头看军师的地图，粗豪而亲切地打听"),
  ("zhangliang", "장군이 달려갈 길을, 보고 있습니다.", "without looking up, a faint warm smile in the voice", "头也不抬，声音里带着淡淡的笑意"),
  ("fankuai", "하하, 그럼 나는 앞만 보겠소!", "a hearty chest laugh, utterly trusting", "从胸腔里爽朗地大笑，完全信任"),
 ]),
 ("cart", {"era": "xingyang", "no": "waited"}, [
  ("liubang", "그날 수레에서, 아이들을 밀어낸 건… 잊어 주게.", "late at night, unable to look at his friend, shame squeezing his throat", "深夜里不敢看老友，羞愧得嗓子发紧"),
  ("xiahouying", "세 번 밀어내셨고, 세 번 다시 태웠습니다.", "plain and steady, no reproach, a driver who never let go", "平静沉稳，没有责备，朴实而坚定"),
  ("liubang", "자네가 아니었으면… 나는, 아비도 아니었어.", "barely audible, breaking, deeply grateful", "几乎听不见，声音破碎，满怀感激"),
 ]),
 ("moon", {"after": 3}, [
  ("hanxin", "그 밤에, 왜 나를 쫓아오셨소.", "quiet, guarded, a question carried for a long time", "低声，戒备，压在心底许久的疑问"),
  ("xiaohe", "장수는 쉽게 얻어도… 그대 같은 이는, 둘이 없으니까.", "an old man's slow warmth, tired and sincere", "老人缓慢的温情，疲惫而真诚"),
  ("hanxin", "…승상의 말이, 먼저 지쳐 있더이다.", "after a silence, moved but hiding it behind dry humor", "沉默片刻，深受感动却用冷幽默掩饰"),
 ]),
 ("birthday", {}, [
  ("luwan", "같은 날 태어나, 같은 술집에서 취했지요.", "reminiscing fondly over a cup, a childhood friend's ease", "举杯怀念往事，发小般随意亲切"),
  ("liubang", "외상은 늘, 자네 이름이었고.", "deadpan, sly, enjoying the old joke", "一本正经地打趣，狡黠得意"),
  ("luwan", "그 외상, 아직 안 갚으셨습니다.", "mock grievance, laughing under the breath", "假装委屈，忍着笑"),
 ]),
 ("silk", {}, [
  ("guanying", "형님은, 싸움이 끝나면 뭘 하시렵니까?", "young and bright by a campfire, idle and friendly", "篝火旁年轻爽朗地闲聊"),
  ("zhoubo", "누에 채반이나 엮지. 손이… 아직 기억하니까.", "gruff, looking at his own scarred hands, unexpectedly gentle", "粗声粗气，看着自己满是伤疤的手，意外地温柔"),
  ("guanying", "그럼 비단은, 제가 대겠습니다.", "grinning, a former silk peddler's promise", "咧嘴一笑，昔日绸缎贩子的承诺"),
 ]),
 ("scars", {}, [
  ("xiaohe", "상처가, 또 늘었구먼.", "old, soft, pained at the sight", "苍老而轻柔，看着心疼"),
  ("caoshen", "세다가 잊었습니다. 일흔까지는, 셌는데.", "dry soldier's shrug, making light of it", "老兵满不在乎地耸肩，轻描淡写"),
  ("xiaohe", "장부에 적어 두게. 그건 내… 꼭 갚겠네.", "slow and solemn, an old clerk's vow", "缓慢而郑重，老书吏的誓言"),
 ]),
 ("drunk", {}, [
  ("liyiji", "오늘은, 발을 씻지 않으십니까?", "an old scholar's teasing courtesy, mischief in every word", "老儒生彬彬有礼地打趣，字字带刺"),
  ("liubang", "또 혼날까 봐, 미리 씻었지.", "sheepish and charming, amused at himself", "讪讪地自嘲，风趣而有魅力"),
  ("liyiji", "그럼 술이나 주시지요. 고양의 술꾼이, 왔습니다.", "proud old drinker, chest out, relishing the words", "老酒徒挺起胸膛，得意地品味每个字"),
 ]),
 ("brothers", {}, [
  ("lishang", "형님, 그 나이에 또 적진에 가십니까?", "a rough younger brother, worry hidden under scolding", "粗声的弟弟，用埋怨掩饰担忧"),
  ("liyiji", "너는 칼로 성을 얻고, 나는 혀로 얻는다.", "old, proud, tapping his own chin, serene", "苍老而自豪，指着自己的嘴，泰然自若"),
  ("lishang", "제 칼은… 형님을 모시러 갈 때, 쓰겠습니다.", "low and firm, a promise with dread beneath it", "低沉坚定，承诺里藏着不祥的预感"),
 ]),
 ("gold", {}, [
  ("zhoubo", "자네, 금을 받았다지?", "blunt accusation, a heavy step closer", "直截了当地质问，沉重地逼近一步"),
  ("chenping", "받았습니다. 맨몸으로 왔으니까요. 남으면, 돌려드리지요.", "perfectly calm, smooth, faintly amused", "从容不迫，圆滑，略带笑意"),
  ("zhoubo", "…뻔뻔한 건지, 곧은 건지.", "a baffled grumble under his breath", "困惑地低声嘟囔"),
 ]),
 ("hongmen", {}, [
  ("jixin", "홍문에서 뛰던 밤, 생각나나?", "low, warm, two soldiers sharing a wineskin", "低沉温暖，两个老兵分饮一袋酒"),
  ("fankuai", "나지. 방패가 그리 무거운 줄, 그날 알았어.", "a rough chuckle turning thoughtful", "粗声一笑，渐渐沉思"),
  ("jixin", "난 그날… 목숨을 한 번, 덤으로 얻은 셈이야.", "very quiet, at peace with a thought he does not explain", "声音很轻，心里已有决定，平静而不解释"),
 ]),
 ("crotch", {}, [
  ("fankuai", "대장군, 젊어서 남의 가랑이 밑을 기었다며?", "tactless and loud, testing him", "口无遮拦地大声试探"),
  ("hanxin", "그날 그를 베었으면… 오늘 그대 앞에, 서지 못했소.", "cold stillness, then calm unshakable pride", "先是冰冷的沉默，继而平静而不可动摇的骄傲"),
  ("fankuai", "…내가 졌소. 술은, 내가 사지.", "caught off guard, then gruff respect", "一时语塞，随后粗声表示敬意"),
 ]),
 ("books", {}, [
  ("zhangliang", "언젠가 천하의 병서를, 함께 추려 보십시다.", "gentle, looking past the war, a rare wish spoken aloud", "温和地望向战争之后，难得说出心愿"),
  ("hanxin", "백여든두 가지라 들었소. 몇이나, 남기겠소?", "dry, interested in spite of himself", "干脆，不由自主地感兴趣"),
  ("zhangliang", "사람을 살린 책만, 남기지요.", "soft and final", "轻柔而笃定"),
 ]),
 ("horseback", {}, [
  ("lujia", "시경과 서경은, 언제 읽으시렵니까?", "polite, persistent, a teacher who will not give up", "有礼而执着，不肯放弃的先生"),
  ("liubang", "말 위에서 천하를 얻는데, 책이 무슨 소용이야.", "swaggering, waving it off, half joking", "大大咧咧地挥手，半开玩笑"),
  ("lujia", "언젠가는… 말에서, 내려오셔야 하니까요.", "quiet, unhurried, the words land heavily", "平静缓慢，话语沉甸甸地落下"),
 ]),
 ("robe", {}, [
  ("liubang", "자네, 그 치렁치렁하던 옷은 어쨌나?", "amused, looking a scholar up and down", "上下打量书生，觉得好笑"),
  ("shusuntong", "짧은 초나라 옷으로 바꿨습니다. 보기 싫어하시기에.", "smooth courtier's bow, unashamed", "圆滑地躬身，毫不脸红"),
  ("liubang", "하하, 눈치 하나는 일품이군.", "delighted laugh from the chest", "从胸腔里开怀大笑"),
 ]),
 ("mother", {"era": "xingyang"}, [
  ("wangling", "어머니는 칼에 엎드리며 말씀하셨소. 한왕을, 섬기라고.", "a hard man holding back tears, every word dragged out", "铁汉强忍泪水，一字一顿"),
  ("liubang", "…그 말씀은, 내가 평생 지고 가지.", "long silence, humbled, very low", "长久沉默，肃然，声音极低"),
 ]),
 ("neck", {"era": "xingyang", "foe": "chenyu"}, [
  ("hanxin", "진여와는, 목이라도 내줄 사이였다지요.", "even, careful, probing an old wound", "平静谨慎地触碰旧伤"),
  ("zhanger", "문경지교… 그 말은, 이제 입에 쓰오.", "an old man's bitterness and longing, sour and slow", "老人的苦涩与怀念，缓慢而酸楚"),
 ]),
 ("envoy", {}, [
  ("yingbu", "네가 사신 앞에서 떠벌렸을 때… 솔직히, 네 목을 벨까 했다.", "a dangerous low growl that turns into a grudging grin", "危险的低吼，渐渐变成勉强的笑意"),
  ("suihe", "알고 있었습니다. 그래서, 먼저 말해 버렸지요.", "light, unafraid, pleased with himself", "轻松无畏，颇为得意"),
  ("yingbu", "…책상물림이, 담이 크군.", "a deep grunt of respect", "低沉地哼一声，表示佩服"),
 ]),
 ("fish", {"far": 1}, [
  ("liubang", "팽 장군, 물고기는 언제 그만두셨소?", "genial, teasing an old outlaw", "和气地打趣老江湖"),
  ("pengyue", "그만둔 적 없소. 요새는… 초나라 군량을, 낚고 있지.", "slow sly drawl, enjoying the punch line", "慢悠悠地卖关子，得意地抖出包袱"),
 ]),
 ("back", {}, [
  ("kuaitong", "장군의 얼굴은, 제후에 그칩니다. 헌데… 등을 보면.", "a fortune-teller's hush, leaning close", "相士般压低声音，凑近耳边"),
  ("hanxin", "등은, 내게 보이지 않는 곳이오.", "wary, closing the subject", "警觉地打断话题"),
  ("kuaitong", "그래서… 제가 말씀드리는 겁니다.", "silken, patient, letting it hang", "柔滑而耐心，意味深长"),
 ]),
 ("seat", {}, [
  ("lizuoche", "패한 장수에게, 어찌 윗자리를 내주십니까.", "humbled old man, puzzled, dignity in defeat", "败军之将，苍老而困惑，不失尊严"),
  ("hanxin", "성안군이 그대 말을 들었으면… 묶인 건, 나였을 거요.", "frank, respectful, rare humility", "坦率而尊敬，难得的谦逊"),
 ]),
 ("riders", {}, [
  ("guanying", "말은 그대들이 더 잘 타는데, 왜 내 밑에 서겠다는 거요?", "honest young commander, a little embarrassed", "诚实的年轻将领，有些不好意思"),
  ("libi", "저희는 진나라 사람이라… 군사들이, 믿지 않을 겁니다.", "stoic cavalryman, facing the truth", "坚忍的骑兵，坦然面对现实"),
  ("guanying", "그럼 이름은 내 것을 쓰시오. 말은, 그대들이 몰고!", "bright decision, clapping a shoulder", "爽快地决定，拍拍对方肩膀"),
 ]),
 ("meat", {}, [
  ("zhangliang", "젊어서 마을 제사의 고기를, 나누셨다지요.", "gently curious, one strategist sizing up another", "温和好奇，谋士之间相互打量"),
  ("chenping", "크기가 다 같아서, 다들 고맙다 하더이다. 천하도… 고기와 같습니다.", "modest tone hiding huge ambition, smooth and dark", "谦逊的语气里藏着巨大的野心，低沉圆滑"),
 ]),
 ("wall", {"era": "xingyang"}, [
  ("jixin", "성이 떨어지면, 어쩔 텐가.", "on a night rampart, low and direct", "夜里的城墙上，低声直问"),
  ("zhouke", "떨어지지 않소. 떨어지면… 그 자리에, 나도 없소.", "iron, blunt, no drama, a decision already made", "铁一般的语气，毫不夸张，早已决定"),
 ]),
 ("debt", {}, [
  ("xiangbo", "그 밤에 그대를 살린 값이… 이리 클 줄은 몰랐소.", "an old warrior sighing, wistful, not regretting", "老将叹息，感慨而不后悔"),
  ("zhangliang", "평생을 갚아도, 남을 빚입니다.", "bowing low, heartfelt", "深深一拜，发自内心"),
 ]),
 ("poor", {}, [
  ("zhonglimei", "끼니도 못 잇던 친구가… 대장군이라니.", "gruff fondness, shaking his head", "粗声而亲切，连连摇头"),
  ("hanxin", "그대가 곁에 있으면, 아직도… 그때 같소.", "unguarded for once, soft and low", "难得卸下防备，低声温柔"),
 ]),
 ("sons", {"era": "xingyang", "far": 1}, [
  ("liubang", "승상이 아들과 아우들을, 모두 군대로 보냈더군.", "reading a letter by lamplight, touched and a little ashamed of his doubt", "灯下读信，感动又为自己的猜疑惭愧"),
  ("xiaohe", "관중을 맡은 늙은이가… 달리, 마음을 보일 길이 없어서요.", "frail, sincere, a tired old steward", "年迈虚弱，真诚疲惫的老管家"),
 ]),
 ("rice", {"era": "xingyang"}, [
  ("liubang", "옛날 외황에서, 그대 집 밥을 몇 달이나 먹었지.", "warm nostalgia, patting his belly", "温暖地怀旧，拍着肚子"),
  ("zhanger", "그때는 몰랐소. 밥값을… 나라로 갚을 사람일 줄은.", "an old man's dry chuckle, honest wonder", "老人干笑，由衷感叹"),
 ]),
 ("general", {"era": "hanzhong"}, [
  ("fankuai", "대장의 단을 쌓는다기에, 난 줄 알고… 목욕까지 했지.", "sheepish confession over a cup, gruff and funny", "端着酒碗难为情地坦白，粗声而逗趣"),
  ("zhoubo", "…나도, 했네.", "after a long pause, flat deadpan, utterly serious", "停顿许久，一本正经，面无表情"),
  ("fankuai", "하하, 그날은 온 군영이 깨끗했겠구먼!", "bursting into a big laugh from the belly", "忍不住从肚子里爆发出大笑"),
 ]),
 ("fourteen", {"after": 2}, [
  ("xiahouying", "그날 제가 조금만 늦었어도… 장군이, 열네 번째였습니다.", "a plain man still shaken by the thought, low", "朴实的人想起来仍心有余悸，低声"),
  ("hanxin", "세고 있었소. 열셋까지.", "low and flat, almost under his breath, a memory he does not let go", "压低嗓门，低沉冷淡，从未忘记的记忆"),
  ("xiahouying", "목숨을 비는 눈이, 아니었지요. 그래서, 멈췄습니다.", "quiet conviction, warm at the end", "平静而笃定，末尾带着温暖"),
 ]),
 ("songs", {"era": "hanzhong"}, [
  ("caoshen", "군사들이, 밤마다 고향 노래를 부릅니다. 말릴까요?", "a veteran by the night fires, lowered voice, uneasy", "老兵在夜里的篝火旁压低声音，有些不安"),
  ("hanxin", "두시오. 그 노래가… 우리 선봉이오.", "calm certainty, eyes on the dark mountains, quiet fire", "平静笃定，望着黑暗的群山，暗藏火焰"),
 ]),
 ("ledger", {}, [
  ("zhangliang", "모두 금을 나를 때, 승상은 문서를 지고 나오셨다지요.", "soft admiration, one planner to another", "轻声赞叹，谋士之间的敬意"),
  ("xiaohe", "금은 한 사람을 먹이고… 장부는, 한 나라를 먹이지.", "an old clerk's dry certainty, slow and hoarse", "老书吏干涩而笃定，缓慢沙哑"),
 ]),
 ("face", {}, [
  ("jixin", "저자에서 저를 대왕으로 알고, 모두 절을 하더이다.", "dry amusement, a soldier telling a small story", "干巴巴的好笑，老兵讲一件小事"),
  ("liubang", "허허, 그래서… 절값은 받았나?", "roguish, tickled, leaning in", "狡黠地凑近，觉得有趣"),
  ("jixin", "받았습니다. 언젠가… 그 값을, 하겠습니다.", "light at first, then something solemn beneath the words", "先是轻松，随后话里透出庄重"),
 ]),
 ("snake", {}, [
  ("fankuai", "대왕, 그 흰 뱀 말이오. 정말… 길을 막을 만큼 컸소?", "bursting with curiosity, rough and childlike", "满心好奇，粗豪又像孩子"),
  ("liubang", "취했었네. 사실은… 두 마리로 보였지.", "conspiratorial whisper, trying not to laugh", "神秘地压低声音，憋着笑"),
  ("fankuai", "하하, 그럼 한 마리는, 아직 살아 있겠소!", "a booming, delighted laugh", "声如洪钟，开怀大笑"),
 ]),
 ("ghosts", {"era": "hanzhong"}, [
  ("zhanghan", "꿈에… 아직도, 그들이 줄을 맞춰 서 있소.", "an old commander haunted, hollow, barely above a whisper", "被亡魂缠绕的老将，空洞，几乎是耳语"),
  ("simaxin", "저는 이름을 부르다, 깹니다. 이십만을… 다 부르지 못하고.", "shaking, guilt choking him", "颤抖，愧疚哽在喉咙"),
  ("zhanghan", "…부르시오. 우리가 아니면, 부를 사람도 없소.", "long silence, then grim duty, very low", "长久沉默，随后是沉重的责任，声音极低"),
 ]),
 ("dance", {"era": "hanzhong"}, [
  ("fankuai", "그대 사람들은, 춤을 추면서 싸운다며?", "curious, leaning in, delighted", "好奇地凑近，觉得有趣"),
  ("fanmu", "춤이 먼저고, 싸움이 뒤요. 발이 맞아야… 칼도, 맞으니까.", "a mountain chief, grounded and proud, slow as a drumbeat", "山中首领，沉稳自豪，像鼓点一样缓慢"),
  ("fankuai", "하하, 그 춤, 나도 가르쳐 주시오!", "eager and booming", "迫不及待，声如洪钟"),
 ]),
 ("hat", {}, [
  ("luwan", "형님, 그 대나무 갓은… 언제까지 쓰시렵니까?", "teasing old friend, a little embarrassed for him", "老友打趣，替他有点难为情"),
  ("liubang", "왕이 되어도, 머리는 하나 아닌가. 이게… 제일 가벼워.", "easy charm, patting his old hat", "随和而有魅力，拍拍旧帽子"),
 ]),
]


def lines() -> dict:
    """인물 → {대사 이름: (글, 영어 지시, 중국어 지시)}"""
    out: dict = {}
    for tid, _, ls in TALKS:
        for who, t, en, zh in ls:
            d = out.setdefault(who, {})
            k = "t_" + tid
            d[k + ("2" if k in d else "")] = (t, en, zh)
    return out


def table() -> list:
    """게임이 읽는 것(data/talks.json): 글은 voices.json에서 찾으므로 누가 어떤 차례로 말하는지만"""
    out = []
    for tid, cond, ls in TALKS:
        seen: dict = {}
        say = []
        for who, *_ in ls:
            seen[who] = seen.get(who, 0) + 1
            say.append([who, "t_" + tid + ("2" if seen[who] > 1 else "")])
        out.append({"id": tid, "who": list(seen), **cond, "say": say})
    return out
