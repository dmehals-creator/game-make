class_name Eras
## 천하: 어느 해에서 시작할 것인가. 열린 시대와 아직 열리지 않은 시대, 그리고 시대마다 따로 남는 저장.
## 이야기의 알맹이는 data/scenarios/<id>.json, 여기는 고르는 화면에 쓰는 말뿐이다.
## 지도는 어느 해에 시작해도 온 천하 한 장이고, 시작하는 해마다 처음 가진 땅만 다르다(design.md 0-10절).

const LIST := [
	{"id": "daze", "year": "209", "name": "대택", "hanja": "大澤", "line": "왕후장상의 씨가 따로 있더냐", "open": false, "who": ["xiangyu"]},
	{"id": "julu", "year": "207", "name": "거록", "hanja": "鉅鹿", "line": "솥을 깨고 배를 가라앉히다", "open": false, "who": ["zhanghan"]},
	{"id": "hanzhong", "year": "206", "name": "한중", "hanja": "漢中", "open": true, "who": ["hanxin", "zhanghan"],
		"line": "불탄 잔도의 안쪽에 갇힌 왕", "text": "서쪽 끝 한중으로 쫓겨난 한왕 유방. 도망치던 한신을 대장군으로 세우고, 관중으로, 동쪽으로, 형양을 지나 해하까지 간다.",
		"goal": "관중에서 해하까지, 끊기지 않는 네 막", "taste": "세 땅에서 시작해 나라를 키운다 · 처음이라면 여기서"},
	{"id": "xingyang", "year": "205", "name": "형양", "hanja": "滎陽", "open": true, "who": ["liubang", "xiangyu"],
		"line": "버티는 자가 이긴다", "text": "팽성에서 오십육만을 잃고 돌아온 유방. 패왕이 군대를 몰고 지도 위를 걸어온다. 정면으로는 이길 수 없다 — 지치게 하라.",
		"goal": "패왕을 지치게 해 해하로 부른다", "taste": "셋째 막부터 시작한다 · 막고, 꾀고, 뒤를 친다"},
	{"id": "wujiang", "year": "202", "name": "오강", "hanja": "烏江", "line": "하늘이 나를 버렸다 하는가", "open": false, "who": ["yuji"]},
]


static func info(id: String) -> Dictionary:
	for e in LIST:
		if e.id == id:
			return e
	return {}


static func open_ids() -> Array:
	return LIST.filter(func(e): return e.open).map(func(e): return e.id)


## 그 해의 저장 자리 이름들: 유방이 맨 앞(hanzhong), 다음은 임금마다(hanzhong_chu …)
static func slots(id: String) -> Array:
	return Lords.list(id).map(func(f): return Lords.slot(id, f))


## 하던 이야기: {id(저장 자리의 이름), era, lord, who(유방이 아니면 그 임금의 이름), date, at(파일 시각), old(예전 지도의 판), act(지금 막의 이름)}. 없거나 이미 끝난 판이면 빈 것
static func saved(id: String) -> Dictionary:
	var path := World.SAVE_DIR + World.auto_slot(id) + ".sav"
	if not FileAccess.file_exists(path):
		return {}
	var w := World.load_slot(World.auto_slot(id))
	if w == null or w.ended != "":
		return {}
	var p := Lords.of_slot(id)
	return {"id": id, "era": p[0], "lord": p[1], "who": w.cname(w.lord(w.player)) if Lords.on(w) else "", "date": w.date_text(), "at": FileAccess.get_modified_time(path), "old": w.old, "act": Acts.name_of(w)}


## 가장 나중에 하던 이야기(era를 주면 그 해에서). 늦게 적힌 파일부터 읽어 이어 할 수 있는 첫 판
static func latest(era := "") -> Dictionary:
	var all := []
	for id in ([era] if era != "" else open_ids()):
		for q in slots(id):
			var path := World.SAVE_DIR + World.auto_slot(q) + ".sav"
			if FileAccess.file_exists(path):
				all.append([FileAccess.get_modified_time(path), q])
	all.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for x in all:
		var s := saved(x[1])
		if not s.is_empty():
			return s
	return {}


## 「한중 · 항우」처럼 부르는 이름
static func called(kept: Dictionary) -> String:
	return info(kept.era).name + (" · " + kept.who if kept.who != "" else "")
