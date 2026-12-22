"""인물 초상(생성형 AI, 운영자 승인 2026-12-22)의 글과 씨앗.
같은 화풍 글(STYLE)에 사람마다 생김새(LOOK)를 붙인다. 그림은 FLUX.2 [klein] 4B(Apache 2.0)로 그린다 — tools/ai/README.md.
생김새는 『사기』『한서』의 묘사와 시대 옷차림에서 잡았다(docs/history.md 12절). 다른 작품의 인물 그림을 흉내 내지 않는다."""

STYLE_A = ("Chinese ink wash portrait painting (shuimo renwu hua) on plain pale rice paper. "
           "Bust portrait, head and chest, head in the upper third of the picture, three-quarter view, of ")
STYLE_B = (" Bold calligraphic brush outlines, layered grey ink washes, visible brush texture, muted mineral pigments with restrained vermilion accents, "
           "detailed expressive face in sharp focus, body loosely painted fading into the empty paper background. No text, no seal, no frame.")
# 다시 그릴 때 쓴 끝 문장(낙관·글씨가 덜 생김) — LOOK의 셋째 칸이 "empty"인 사람
STYLE_B2 = STYLE_B.replace("No text, no seal, no frame.", "The background is completely empty paper: no writing, no calligraphy, no signature, no red seal, no frame.")

# 옷차림의 바탕: 진(秦)~한 초
ARMOR = "Qin-dynasty lamellar armor of small dark leather plates laced with red cords"
BLACK_ARMOR = "black-lacquered Qin-dynasty lamellar armor laced with dark cords"

# id: (씨앗, 생김새[, "empty"])
LOOK = {
    # ---- 한(漢)
    "liubang": (121, "the King of Han of the year 206 BC, about fifty years old, high-bridged nose, prominent forehead, long handsome black beard and moustache, warm crafty smile and confident half-lidded eyes. On top of his head is a small narrow brimless cap of lacquered bamboo bark that rises like an upright flat board from the topknot, tied with thin cords under the chin; no wide brim, no straw hat. He wears a dark red silk robe with wide black borders and crossed collar."),
    "xiaohe": (22, "the chief minister of Han of the year 206 BC, about fifty-five years old, thin scholarly face, tired but kind eyes with fine wrinkles, neat grey-streaked goatee. He wears a small black gauze official cap with a writing brush tucked behind his ear and a dark blue-grey robe with crossed collar, holding a bundle of bamboo slips against his chest."),
    "zhangliang": (23, "a brilliant strategist of the year 206 BC, a man about forty years old with a delicate, refined, beautiful almost feminine face, pale skin, slender arched eyebrows, calm gentle eyes and a faint knowing smile, clean-shaven. His hair is in a topknot with a jade hairpin. He wears a plain pale grey-white scholar's robe with crossed collar."),
    "fankuai": (12, "a burly fearless warrior of the early Han dynasty, once a dog butcher, about forty years old, thick neck, broad face, huge round glaring eyes, wild bristling black beard and hair standing up, simple iron helmet cap. He wears Qin-dynasty lamellar armor of large dark plates over a rough red robe."),
    "xiahouying": (24, "the charioteer general of the early Han dynasty, about forty-five years old, sun-tanned weathered face, friendly crinkled eyes, short full beard and a broad open smile. A brown cloth cap is tied over his topknot. He wears a sleeveless lamellar vest over a brown-red robe, with leather chariot reins slung over one shoulder."),
    "caoshen": (25, "a veteran general of the early Han dynasty, once a prison warden, about fifty years old, square jaw, an old sword scar across one cheek, thick short beard, steady hard eyes. He wears a black cloth cap and " + ARMOR + " over a dark red robe."),
    "zhoubo": (126, "a blunt honest general of the early Han dynasty, once a basket weaver and funeral flute player, about fifty years old, plain broad face, very thick heavy eyebrows, big nose, stubborn closed mouth, rough short beard, a full head of coarse black hair combed up into a simple topknot, no shaved sides. He wears heavy dark lamellar armor over a coarse brown robe."),
    "guanying": (127, "a dashing young cavalry commander of the early Han dynasty, about thirty years old, lean handsome face, bright bold eyes, thin moustache, confident grin. Bareheaded, his long black hair is tied up in a high topknot with a red cord, a few loose strands in the wind. He wears short light lamellar armor of small dark plates over a red robe."),
    "lishang": (28, "a practical captain of the early Han dynasty, about forty-five years old, stocky, round weather-beaten face, broad moustache, calm narrow eyes. He wears a dark cloth headwrap and dark lamellar armor over a moss-green robe."),
    "liyiji": (71, "an eccentric old scholar of the year 206 BC, over sixty years old, tall and gaunt, long wispy white beard, red drinker's nose, laughing bright eyes and one raised eyebrow. Thin messy white hair tied up in a loose topknot with a simple wooden hairpin and a strip of green cloth, no hat, no brim. He wears a faded green robe with crossed collar, a brown wine gourd hanging at his side.", "empty"),
    "luwan": (130, "a cheerful courtier of the early Han dynasty, about fifty years old, soft plump friendly face, gentle eyes, neat thin beard. He wears a small black brimless Han-dynasty cap perched on his topknot, black hair visible at the temples, and a fine dark green silk robe with patterned borders and crossed collar."),
    "jixin": (31, "a loyal officer of the early Han dynasty, about forty-eight years old, high-bridged nose and long black beard, solemn resolute eyes, dignified and calm as if ready to give his life. He wears a simple black cap and dark lamellar armor over a red robe."),
    "hanxin": (11, "a proud young general of the early Han dynasty, about twenty-seven years old, tall and lean, sharp intelligent eyes, straight thick eyebrows, high cheekbones, light stubble, black hair tied up in a topknot wrapped with a dark red cloth band. He wears " + ARMOR + " over a deep red robe with crossed collar."),
    # ---- 삼진과 관동의 왕들
    "zhanghan": (32, "a famous veteran general of the fallen Qin dynasty, about fifty-five years old, gaunt dignified face, deep sorrowful eyes, iron-grey hair and beard, furrowed brow. He wears a black general's cap tied under the chin and " + BLACK_ARMOR + " over a black robe."),
    "zhangping": (33, "a Qin officer, about forty-five years old, gaunt blunt face, black beard, suspicious frown. His hair is tied in a side topknot. He wears " + BLACK_ARMOR + " over a dark grey robe."),
    "zhaoben": (72, "a lean tough ancient Chinese Qin officer, about forty years old, hooked nose, thin drooping moustache, wary sidelong glance. His hair is tied in a topknot leaning to the right side of the head, wrapped with a dark red cloth strip, bare forehead, no hat, no helmet, no brim. He wears black-lacquered Qin-dynasty lamellar armor laced with dark cords over a grey robe.", "empty"),
    "neishibao": (35, "a Qin city governor, about fifty years old, thin bureaucrat's face, sunken cheeks, small anxious eyes, sparse goatee. He wears a black official cap tied under the chin and a black robe with grey borders and crossed collar."),
    "simaxin": (36, "a former prison clerk who became a petty king in 206 BC, about fifty years old, narrow cunning eyes, fleshy cheeks, thin lips with a polite false smile, small pointed beard. Bareheaded, his long black hair is pulled up into a neat high topknot encircled at its base by one small plain gold ring, with a long jade hairpin through it; no hat, no crown, no cap, no headband. He wears an ornate dark blue robe with crossed collar."),
    "dongyi": (37, "a petty king of the year 206 BC, about forty-five years old, heavyset with thick jowls, small greedy eyes, bristly moustache. Bareheaded, his long black hair is pulled up into a neat high topknot encircled at its base by one small plain gold ring, with a long jade hairpin through it; no hat, no crown, no cap, no headband. He wears a showy yellow-brown robe over dark lamellar armor."),
    "shenyang": (38, "a smooth urbane nobleman of the year 206 BC, about forty years old, well-groomed moustache and small beard, smiling calculating eyes. He wears a small dark crown over his topknot, no wide brim, and a teal silk robe with patterned borders and crossed collar."),
    "weibao": (39, "a haughty prince of the royal house of Wei in 206 BC, about thirty-eight years old, long aristocratic face, raised chin, thin moustache, cold half-closed eyes. Bareheaded, his long black hair is pulled up into a neat high topknot encircled at its base by one small plain gold ring, with a long jade hairpin through it; no hat, no crown, no cap, no headband. He wears an elaborate purple robe with crossed collar."),
    "baizhi": (40, "a barely grown young general of the year 206 BC, about twenty years old, baby-faced with smooth round cheeks, pouting arrogant lips, wide eyes, no beard. Bareheaded, his glossy black hair is tied in a high topknot with a purple cord. He wears brand-new shiny lamellar armor with a purple scarf."),
    "fengjing": (41, "a lean cavalry general of the year 206 BC, about thirty-five years old, long narrow face, high cheekbones, short beard, sharp far-seeing eyes. Bareheaded, his black hair is tied up in a tight topknot wrapped with a black leather strip, no hat, no helmet. He wears light lamellar armor with a purple scarf."),
    # ---- 초(楚)
    "xiangyu": (42, "the Hegemon-King of Western Chu, about twenty-seven years old, a gigantic man of overwhelming presence, powerful neck and shoulders, strong jaw, thick sword-like eyebrows, blazing fierce eyes, short dense black beard, wild mane-like black hair bound by a bronze crown. He wears black and bronze lamellar armor and a heavy black cloak, looking down at the viewer with proud contempt."),
    "fanzeng": (43, "an old master strategist of Chu, over seventy years old, white hair and long white beard, hooked nose, piercing eagle eyes under long white eyebrows, deep wrinkles. He wears a plain dark brimless cloth cap and a dark brown robe with crossed collar, leaning on a wooden staff."),
    "longju": (44, "a huge fierce warrior of Chu, about thirty-five years old, broken nose, scar through one eyebrow, savage grin, thick black beard. He wears dark lamellar armor with bronze studs over a yellow-brown robe."),
    "zhonglimei": (45, "a calm dignified general of Chu, about forty years old, long face, thoughtful deep-set eyes, trimmed beard. His hair is wrapped in a simple dark brown cloth headscarf knotted at the back over the topknot, no hat, no brim. He wears dark lamellar armor over an ochre robe with crossed collar."),
    "jibu": (46, "an upright gallant warrior of Chu, about thirty-five years old, clear steady gaze, straight strong nose, clean short beard, firm honest mouth, black topknot. He wears dark lamellar armor over an ochre-brown robe."),
    "xiangbo": (47, "a genial old nobleman of Chu, about fifty-five years old, gentle drooping eyes, rounded face, soft grey beard. Bareheaded, his grey hair is tied up in a neat topknot held by a jade hairpin, no hat. He wears a rich ochre robe with cloud-pattern borders and crossed collar."),
    "chenping": (48, "a strikingly handsome strategist of the year 206 BC, a tall man about thirty-five years old, smooth fair face like polished jade, long elegant eyes, a sly half-smile, thin moustache. He wears a small brimless black gauze cap on his topknot and an elegant ivory robe with dark green borders and crossed collar."),
    # ---- 숨은 인재·떠도는 사람
    "fanmu": (49, "a tribal chieftain of the Ba people of ancient Sichuan, about forty-five years old, sun-dark rugged face, broad cheekbones, hair in a mallet-shaped bun, bronze earrings, proud open smile. A tiger pelt lies over one shoulder of his hemp garment, and he holds a wooden plank shield."),
    "libi": (50, "a veteran Qin cavalryman, about forty years old, weather-beaten face, squinting eyes, grey stubble. Bareheaded, his grey-streaked black hair is tied in a rough side topknot with a leather cord. He wears a worn leather riding vest over a grey robe with crossed collar, a horsewhip in hand."),
    "luojia": (51, "a stocky Qin cavalryman, about thirty-five years old, broad nose, cheerful gap-toothed grin, short beard. Bareheaded, his coarse black hair is tied in a side topknot. He wears a worn leather riding vest over a brown robe."),
    "shentujia": (52, "an extremely strong crossbow soldier of the year 206 BC, about thirty years old, square stubborn jaw, thick neck, straight honest eyes, black topknot with a red headband. He wears simple soldier's lamellar armor and carries a large wooden crossbow on his shoulder."),
    "lujia": (53, "an elegant diplomat scholar of Chu, about thirty-five years old, lively intelligent eyes, a pleasant smile, thin moustache and small chin beard. He wears a small brimless black cap on his topknot and a pale green robe with crossed collar, one hand raised in a graceful speaking gesture."),
    "wangling": (54, "a big-hearted gallant leader from Pei county, about fifty-five years old, broad ruddy face, thick grey beard, proud straightforward eyes. He wears a brown headwrap and a dark red-brown robe with a fur collar over lamellar armor."),
    "shusuntong": (55, "a shrewd master of court ritual, about fifty years old, round face, clever smiling eyes, neat grey-black beard. He wears a tall narrow brimless black ceremonial cap and a short dark robe with crossed collar, holding a long wooden court tablet in both hands."),
    "zhanger": (56, "a distinguished famous gentleman of Wei, about sixty years old, noble long face, silver beard, wise calm eyes. Bareheaded, his silver hair is tied up in a neat topknot held by a jade hairpin, no hat. He wears a formal dark plum robe with crossed collar."),
    # ---- 정형 전투·영웅 고르기
    "chenyu": (57, "a proud scholar-general of Zhao, about forty-five years old, stiff upright posture, thin pointed beard, disdainful eyes. Bareheaded, his black hair is tied up in a tight topknot held by a small bronze hair crown and pin, no hat. He wears light lamellar armor over a blue-grey robe with crossed collar."),
    "lizuoche": (58, "a wise strategist of Zhao, about fifty years old, thin face, sharp calm eyes, long grey-streaked beard. He wears a plain brimless cloth cap and a worn blue-grey robe with crossed collar."),
    "yuji": (59, "a beautiful young woman of Chu in 206 BC, about twenty-two years old, gentle melancholic eyes, soft oval face, long black hair tied low at the back with a simple jade ornament. She wears a layered deep red and ivory robe with crossed collar."),
}


def prompt(cid: str) -> str:
    return STYLE_A + LOOK[cid][1] + (STYLE_B2 if len(LOOK[cid]) > 2 else STYLE_B)


if __name__ == "__main__":
    import json
    import sys
    ids = sys.argv[1:] or list(LOOK)
    print(json.dumps([{"id": i, "seed": LOOK[i][0], "w": 640, "h": 832, "prompt": prompt(i)} for i in ids], ensure_ascii=False, indent=1))
