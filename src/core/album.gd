class_name Album
## 기록첩: 판이 끝나도 남는 것 — 함께한 사람 · 걸어 본 갈림길 · 만난 기연 · 손에 넣은 보물 · 협공 · 판의 이름.
## user://album.cfg 한 장. 지도는 저절로 저장할 때마다 sync()로 맞추고, 싸움은 mark("duos", 사람)로 적는다.
## 숙제가 아니라 '가지 않은 길'을 보여 주는 책이다: 채운다고 힘이 세지지 않고, 채우라고 재촉하지도 않는다.

const PATH := "user://album.cfg"
const KINDS := ["people", "ways", "meets", "relics", "duos", "names", "lords"]      # lords = 천하를 얻은 임금(저장 자리의 이름)
const RUNS_KEPT := 12
const UPSET := 1.25            # 적의 힘이 우리의 몇 배부터 '더 강한 적'인가(파부침주)

## 판의 이름: 위에서부터 보고 처음 맞는 것이 그 판의 이름이 되고, 함께 맞은 것도 기록첩에 남는다.
## 뜻과 나온 곳은 docs/history.md 19절(형양은 23절). scen이 있으면 그 시대의 이야기에서만 얻는다.
const NAMES := [
	{"id": "beishui", "scen": "xingyang", "name": "배수지진", "hanja": "背水之陣", "mean": "강을 등지고 진을 치다", "how": "정형에서 강을 등지고 직접 싸워 조를 깨뜨리고, 해하에서 이긴다"},
	{"id": "juantu", "scen": "xingyang", "name": "권토중래", "hanja": "捲土重來", "mean": "흙먼지를 일으키며 다시 오다", "how": "해하에서 한 번 지고도 다시 일어나 이긴다"},
	{"id": "pofu", "name": "파부침주", "hanja": "破釜沈舟", "mean": "솥을 깨고 배를 가라앉히다", "how": "우리보다 강한 적과 직접 싸워 두 번 이긴다"},
	{"id": "guoshi", "name": "국사무쌍", "hanja": "國士無雙", "mean": "나라에 둘도 없는 인재", "how": "직접 싸워 네 번 이긴다"},
	{"id": "zhibi", "name": "지피지기", "hanja": "知彼知己", "mean": "적을 알고 나를 알다", "how": "직접 싸워 전공 「갑」을 세 번 세운다"},
	{"id": "yiyi", "scen": "xingyang", "name": "이일대로", "hanja": "以佚待勞", "mean": "쉬면서 지친 적을 기다리다", "how": "패왕의 지침이 아흔을 넘은 뒤 해하에서 이긴다"},
	{"id": "dongben", "scen": "xingyang", "name": "동분서주", "hanja": "東奔西走", "mean": "동으로 뛰고 서로 달리다", "how": "팽월의 유격으로 초의 뒤를 여섯 번 치고 이긴다"},
	{"id": "baiju", "scen": "xingyang", "name": "백구과극", "hanja": "白駒過隙", "mean": "흰 망아지가 문틈을 지나듯 빠르다", "how": "두 해 안에 해하에서 이긴다"},
	{"id": "yuefa", "scen": "hanzhong", "name": "약법삼장", "hanja": "約法三章", "mean": "법은 세 가지뿐, 백성이 먼저 기뻐하다", "how": "온 땅의 민심을 두루 높여 관중을 얻는다"},
	{"id": "tuotu", "scen": "hanzhong", "name": "동여탈토", "hanja": "動如脫兎", "mean": "달아나는 토끼처럼 빠르다", "how": "아홉 달 안에 관중을 얻는다"},
	{"id": "guidao", "name": "병자궤도", "hanja": "兵者詭道", "mean": "싸움이란 속이는 길이다", "how": "계략을 열네 번 넘게 통하게 한다"},
	{"id": "buzhan", "scen": "hanzhong", "name": "부전이굴", "hanja": "不戰而屈", "mean": "싸우지 않고 굽히게 하다", "how": "싸움은 세 번까지만 하고 관중을 얻는다"},
	{"id": "duoduo", "name": "다다익선", "hanja": "多多益善", "mean": "많으면 많을수록 좋다", "how": "서른 사람을 모은다"},
	{"id": "andu", "scen": "hanzhong", "name": "암도진창", "hanja": "暗渡陳倉", "mean": "몰래 진창으로 건너가다", "how": "잔도를 고치는 척하고 옛길로 진창을 친다"},
	{"id": "qiankun", "scen": "xingyang", "name": "건곤일척", "hanja": "乾坤一擲", "mean": "하늘과 땅을 걸고 한 번 던지다", "how": "홍구의 맹세를 깨고 뒤쫓아 해하에서 이긴다"},
	{"id": "hezong", "scen": "lords", "name": "합종연횡", "hanja": "合從連衡", "mean": "세로로 모으고 가로로 잇다", "how": "화친을 네 번 맺으며 천하를 얻는다"},
	{"id": "gaishi", "scen": "lords", "name": "개세영웅", "hanja": "蓋世英雄", "mean": "힘은 산을 뽑고 기운은 세상을 덮다", "how": "항우로 천하를 얻는다"},
	{"id": "wanghou", "scen": "lords", "name": "왕후장상", "hanja": "王侯將相", "mean": "왕과 장수의 씨가 어찌 따로 있으랴", "how": "유방도 항우도 아닌 임금으로 천하를 얻는다"},
	{"id": "zhonggua", "scen": "lords", "name": "중과부적", "hanja": "衆寡不敵", "mean": "적은 수로 많은 수를 당하지 못하다", "how": "다른 한 나라가 천하를 기울인다"},
	{"id": "weijia", "scen": "xingyang", "name": "위가해내", "hanja": "威加海內", "mean": "위엄이 온 천하에 미치다", "how": "해하에서 이긴다"},
	{"id": "huanding", "scen": "hanzhong", "name": "환정삼진", "hanja": "還定三秦", "mean": "돌아와 삼진을 평정하다", "how": "관중을 얻는다"},
	{"id": "yibai", "name": "일패도지", "hanja": "一敗塗地", "mean": "한 번 패해 땅에 뒹굴다", "how": "마지막까지 지키던 성을 잃는다"},
	{"id": "yexing", "scen": "hanzhong", "name": "금의야행", "hanja": "錦衣夜行", "mean": "비단옷을 입고 밤길을 걷다", "how": "때를 놓친다"},
	{"id": "yanghu", "scen": "xingyang", "name": "양호유환", "hanja": "養虎遺患", "mean": "범을 길러 근심을 남기다", "how": "때를 놓쳐 천하가 홍구로 나뉜다"},
]

## 시험·사진에서는 false — 파일에 쓰지 않는다
static var live := true
static var runs: Array = []            # 끝난 판, 새것이 앞: {name, how, date, months, people}
static var _d: Dictionary = {}         # 갈래 → {id: 몇 번째 판에서 처음}
static var _opened := false


static func open() -> void:
	if _opened:
		return
	_opened = true
	for k in KINDS:
		_d[k] = {}
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK and cf.load(PATH + ".tmp") != OK:      # .tmp: 제자리에 앉히다 꺼진 것
		return
	for k in KINDS:
		var v = cf.get_value("album", k, {})
		if v is Dictionary:
			_d[k] = v
	var r = cf.get_value("album", "runs", [])
	if r is Array:
		runs = r.filter(func(x): return x is Dictionary and x.has("name"))


static func save() -> void:
	if not live:
		return
	var cf := ConfigFile.new()
	for k in KINDS:
		cf.set_value("album", k, _d[k])
	cf.set_value("album", "runs", runs)
	if cf.save(PATH + ".tmp") == OK:
		World.settle(PATH)


static func has(kind: String, id: String) -> bool:
	open()
	return _d[kind].has(id)


static func count(kind: String) -> int:
	open()
	return _d[kind].size()


## 그 시대의 이야기에서 얻을 수 있는 이름들
static func names_for(scen: String) -> Array:
	return NAMES.filter(func(n): return n.get("scen", scen) == scen)


static func is_empty() -> bool:
	open()
	return KINDS.all(func(k): return _d[k].is_empty())


## 하나 적는다. 처음이면 true
static func mark(kind: String, id: String, now_save: bool = true) -> bool:
	open()
	if id == "" or _d[kind].has(id):
		return false
	_d[kind][id] = runs.size() + 1
	if now_save:
		save()
	return true


## 지금 세상에 있는 것을 기록첩에 옮긴다(저절로 저장할 때마다). 이 판에서 처음 적힌 것은 w.fresh에도 모아 끝에 보여 준다.
static func sync(w: World) -> void:
	open()
	var now := {"people": ours(w), "ways": [], "meets": w.met.keys(), "relics": w.vault.duplicate()}
	for q in ways_of(w):
		for i in q.picks:
			now.ways.append("%s/%d" % [q.id, i])
	for cid in now.people:
		now.relics.append_array(w.chars[cid].get("relics", []))
	var any := false
	for k in now:
		for id in now[k]:
			any = _note(w, k, id) or any
	if any:
		save()


static func _note(w: World, kind: String, id: String) -> bool:
	if not mark(kind, id, false):
		return false
	if not w.fresh.has(kind):
		w.fresh[kind] = []
	w.fresh[kind].append(id)
	return true


## 우리 사람(잠시 떠난 사람도)
static func ours(w: World) -> Array:
	return w.chars.keys().filter(func(x): return w.chars[x].faction == w.player and w.chars[x].status in ["active", "away"])


## 이 판에서 지나온 갈림길: [{id, title, picks: [고른 번호…], labels: […]}] — 연대기에서 읽으므로 옛 저장에서도 나온다
static func ways_of(w: World) -> Array:
	var out := []
	var at := {}
	var evs := w.all_events()
	for e in w.chronicle:
		if e.get("kind", "") != "choice":
			continue
		for ev in evs:
			var cs: Array = ev.get("choices", [])
			for i in cs.size():
				if e.text != "%s — %s" % [ev.title, cs[i].label]:
					continue
				if not at.has(ev.id):
					at[ev.id] = out.size()
					out.append({"id": ev.id, "title": ev.title, "picks": [], "labels": cs.map(func(c): return c.label)})
				var q: Dictionary = out[at[ev.id]]
				if not i in q.picks:
					q.picks.append(i)
	return out


static func months_of(w: World) -> int:
	return w.played()


## 끝난 판에 맞는 이름들(첫째가 이 판의 이름)
static func names_of(w: World) -> Array:
	if w.ended == "defeat":
		return ["yibai"]
	if w.ended != "victory":
		return ["zhonggua" if Lords.on(w) else "yanghu" if w.scen_id == "xingyang" else "yexing"]
	return _names(w, "lords" if Lords.on(w) else w.scen_id)


## 첫 막(관중으로)이 끝났을 때 한 번: 한중의 이름들을 적는다. 돌려주는 값은 새로 맞은 이름들
static func close_act(w: World) -> Array:
	if w.flags.has("album_act1"):
		return []
	sync(w)
	var ns := _names(w, "hanzhong")
	w.flags["album_act1"] = ns
	for id in ns:
		_note(w, "names", id)
	save()
	return ns


static func _names(w: World, scen: String) -> Array:
	var st := w.stats
	var sup := 0.0
	var ps := w.provs_of(w.player)
	for p in ps:
		sup += float(w.provs[p].support)
	var ok := {
		"pofu": int(st.get("upset", 0)) >= 2,
		"guoshi": int(st.get("direct", 0)) >= 4,
		"zhibi": int(st.get("feats", 0)) >= 3,
		"yuefa": sup / maxf(1.0, ps.size()) >= 60.0,
		"tuotu": months_of(w) <= 9,
		"guidao": int(st.schemes_ok) >= 14,
		"buzhan": int(st.won) <= 3,
		"duoduo": ours(w).size() >= 30,
		"andu": int(st.get("surprise", 0)) >= 1,
		"huanding": true,
		"beishui": int(st.get("sp_jingxing", 0)) >= 1,
		"juantu": int(st.get("gaixia_lost", 0)) >= 1,
		"yiyi": int(st.get("tired_at", 0)) >= 90,
		"dongben": int(st.get("raids", 0)) >= 6,
		"baiju": w.since() <= 24,
		"qiankun": w.flags.has("xy_chase"),
		"hezong": int(st.get("pacts", 0)) >= 4,
		"gaishi": w.player == Lords.CHU,
		"wanghou": w.player != Lords.CHU,
		"weijia": true}
	return names_for(scen).filter(func(n): return ok.get(n.id, false)).map(func(n): return n.id)


static func name_info(id: String) -> Dictionary:
	for n in NAMES:
		if n.id == id:
			return n
	return {}


## 판이 끝났을 때 한 번: 이름을 적고 지난 판 목록에 넣는다. 돌려주는 값은 이 판의 이름들
static func finish(w: World) -> Array:
	sync(w)
	var ns := names_of(w)
	if w.flags.has("album_done"):
		return ns
	w.flags["album_done"] = true
	for id in ns:
		_note(w, "names", id)
	if w.ended == "victory":
		_note(w, "lords", Lords.slot(w.start_id, w.player))
	runs.push_front({"name": ns[0], "scen": w.start_id, "who": w.player, "lord": w.cname(w.lord(w.player)), "how": w.ended, "date": w.date_text(), "months": months_of(w), "people": ours(w).size()})
	runs.resize(mini(runs.size(), RUNS_KEPT))
	save()
	return ns


## 사진용: 몇 판 놀아 본 기록첩(파일에는 쓰지 않는다)
static func demo(w: World, full := false) -> void:
	live = false
	open()
	for k in KINDS:
		_d[k] = {}
	for cid in ours(w) + ["simaxin", "dongyi", "zhaoben", "fanmu", "shentujia", "lujia", "wangling", "chenping"]:
		_d.people[cid] = 1
	for q in ["plank/0", "hanxin_flees/0", "dengtan/0", "surrender_offer/0", "surrender_offer/1", "henan_submits/0", "emperor_yi/0", "spy_caught/1"]:
		_d.ways[q] = 1
	for q in ["shoe", "smith", "doctor", "wallbooks", "tigers", "refugees"]:
		_d.meets[q] = 1
	for q in ["night_sword", "salve", "wall_books"]:
		_d.relics[q] = 1
	for q in ["fankuai", "zhangliang", "guanying", "xiahouying", "caoshen"]:
		_d.duos[q] = 1
	for q in ["andu", "huanding", "yibai", "tuotu"]:
		_d.names[q] = 1
	for q in ["xy_gather/0", "xy_weibao/1", "xy_suihe/0", "xy_barrels/0", "xy_two_men/0", "xy_jixin/0", "xy_guangwu/0", "xy_honggou/0", "xy_honggou/1"]:
		_d.ways[q] = 1
	for q in ["yiyi", "weijia"]:
		_d.names[q] = 1
	runs = [{"name": "tuotu", "how": "victory", "date": "기원전 205년 1월", "months": 9, "people": 21},
		{"name": "andu", "how": "victory", "date": "기원전 205년 5월", "months": 13, "people": 28},
		{"name": "yibai", "how": "defeat", "date": "기원전 206년 9월", "months": 5, "people": 12}]
	if not full:
		return
	for cid in w.chars:
		_d.people[cid] = 1
	for e in w.scen.events:
		for i in e.get("choices", []).size():
			_d.ways["%s/%d" % [e.id, i]] = 1
	for m in Encounters.data().meets:
		_d.meets[m.id] = 1
	for t in Encounters.data().treasures:
		_d.relics[t] = 1
	for n in NAMES:
		_d.names[n.id] = 1
