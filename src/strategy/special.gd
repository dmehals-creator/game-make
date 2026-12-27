class_name Special
## 사서에 이름이 남은 싸움: 지도에서 그 땅을 치거나 지킬 때, 그 싸움만의 모습으로 직접 싸운다.
## 자료는 시나리오의 "special" 목록. 맡기면 여느 싸움처럼 셈만 한다.
##   side attack|defend · to 땅 · hero [이끌 수 있는 영웅] · foe 땅을 지닌(쳐들어온) 세력 · leader 적장
##   flag 켜져 있어야 하는 표시 · open 기습일 때만 · near 지킬 때 이웃 땅에서도 달려올 수 있는 곳
##   battle "classic"(강을 등진 정형의 싸움) · 열전의 싸움 이름 · 없으면 여느 싸움에 아래를 더함
##   cards [[큰 글, 작은 글], …] 싸움 앞의 장면 · backs 적이 등을 보이고 있는 초 · half 적의 앞줄이 강을 반쯤 건너는 중 · sky 하늘(night 밤)
##   button 단추 글 · note 한 줄 풀이 · place 싸움터 이름

## a = 치는 쪽 기준 공격 정보(Orders.make_attack, World.incoming)
static func find(w: World, a: Dictionary, defending: bool, hero: String) -> Dictionary:
	for s in w.scen.get("special", []):
		if (s.get("side", "attack") == "defend") != defending or s.get("to", "") != a.get("to", ""):
			continue
		if s.has("hero") and not hero in s.hero:
			continue
		if s.has("foe") and (a.get("faction", "") if defending else w.owner(a.to)) != s.foe:
			continue
		if s.has("leader") and a.get("leader", "") != s.leader:
			continue
		if s.has("flag") and not w.flags.get(s.flag, false):
			continue
		if s.get("open", false) and not a.get("surprise", false):
			continue
		return s
	return {}


## 지키는 싸움에 이 영웅이 나갈 수 있나: 그 땅에 있거나, 이름난 싸움이면 이웃 땅에서도 달려간다
static func can_reach(w: World, a: Dictionary, hero: String) -> bool:
	var at: String = w.chars[hero].at
	if at == a.to:
		return true
	var s := find(w, a, true, hero)
	return not s.is_empty() and at in s.get("near", []) and w.is_mine(at)


## 전투 장면에 넘길 설정에 이 싸움만의 것을 얹는다. base = 열전 설정(battle이 열전 이름일 때)
static func dress(s: Dictionary, cfg: Dictionary, base: Dictionary, when: String) -> Dictionary:
	var out := cfg.duplicate(true)
	if s.is_empty():
		return out
	out["special"] = s.id
	out["when"] = when
	if s.has("place"):
		out["place"] = s.place
		out["hanja"] = ""                    # 성이 아니라 들과 강에서 싸운다
	match String(s.get("battle", "")):
		"classic":
			out["classic"] = true
		"":
			for k in ["cards", "backs", "half", "sky"]:
				if s.has(k):
					out[k] = s[k]
			if s.has("half") or s.has("backs"):
				out["kind"] = "field"
				out["river"] = s.get("half", false)
				out["reeds"] = false
		_:
			var keep := {}
			for k in ["story", "sky", "kind", "terrain", "defending", "wall"]:
				if base.has(k):
					keep[k] = base[k]
			out.merge(keep, true)
			out["ratio"] = clampf(lerpf(float(base.get("ratio", 1.0)), float(cfg.get("ratio", 1.0)), 0.5), 0.8, 2.0)
	return out
