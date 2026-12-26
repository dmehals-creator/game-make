class_name Eras
## 천하: 어느 해에서 시작할 것인가. 열린 시대와 아직 열리지 않은 시대, 그리고 시대마다 따로 남는 저장.
## 이야기의 알맹이는 data/scenarios/<id>.json, 여기는 고르는 화면에 쓰는 말뿐이다.

const LIST := [
	{"id": "daze", "year": "209", "name": "대택", "hanja": "大澤", "line": "왕후장상의 씨가 따로 있더냐", "open": false, "who": ["xiangyu"]},
	{"id": "julu", "year": "207", "name": "거록", "hanja": "鉅鹿", "line": "솥을 깨고 배를 가라앉히다", "open": false, "who": ["zhanghan"]},
	{"id": "hanzhong", "year": "206", "name": "한중", "hanja": "漢中", "open": true, "who": ["hanxin", "zhanghan"],
		"line": "불탄 잔도의 안쪽에 갇힌 왕", "text": "서쪽 끝 한중으로 쫓겨난 한왕 유방. 도망치던 한신을 대장군으로 세우고, 옛 진나라 땅 관중으로 돌아간다.",
		"goal": "관중 세 땅을 얻는다", "taste": "작게 시작해 나라를 키운다 · 처음이라면 여기서"},
	{"id": "xingyang", "year": "205", "name": "형양", "hanja": "滎陽", "open": true, "who": ["liubang", "xiangyu"],
		"line": "버티는 자가 이긴다", "text": "팽성에서 오십육만을 잃고 돌아온 유방. 패왕이 군대를 몰고 지도 위를 걸어온다. 정면으로는 이길 수 없다 — 지치게 하라.",
		"goal": "패왕을 지치게 해 해하로 부른다", "taste": "유방으로도 한신으로도 싸운다 · 막고, 꾀고, 뒤를 친다"},
	{"id": "wujiang", "year": "202", "name": "오강", "hanja": "烏江", "line": "하늘이 나를 버렸다 하는가", "open": false, "who": ["yuji"]},
]


static func info(id: String) -> Dictionary:
	for e in LIST:
		if e.id == id:
			return e
	return {}


static func open_ids() -> Array:
	return LIST.filter(func(e): return e.open).map(func(e): return e.id)


## 하던 이야기: {id, date, at(파일 시각)}. 없거나 이미 끝난 판이면 빈 것
static func saved(id: String) -> Dictionary:
	var path := World.SAVE_DIR + World.auto_slot(id) + ".sav"
	if not FileAccess.file_exists(path):
		return {}
	var w := World.load_file(path)
	if w == null or w.ended != "":
		return {}
	return {"id": id, "date": w.date_text(), "at": FileAccess.get_modified_time(path)}


## 가장 나중에 하던 이야기
static func latest() -> Dictionary:
	var best := {}
	for id in open_ids():
		var s := saved(id)
		if not s.is_empty() and (best.is_empty() or int(s.at) > int(best.at)):
			best = s
	return best
