class_name Lessons
# 진 판에서 배울 것: 이 판에 쓰지 않은 것과 모자랐던 것을 기록(stats)과 지금의 땅에서 찾아, 다음에 해 볼 것 두 가지만 말한다.
# 꾸짖지 않는다. 규칙 파일이므로 Game을 부르지 않는다.

const MOST := 2


static func of(w: World) -> Array:
	if w.ended == "" or w.ended == "victory":
		return []
	return (_lords(w) if Lords.on(w) else _hegemon(w) if Hegemon.on(w) else _plain(w)).slice(0, MOST)


static func _n(w: World, k: String) -> int:
	return int(w.stats.get(k, 0))


## 패왕의 군대가 걸어 다니는 판(형양)
static func _hegemon(w: World) -> Array:
	var out := []
	if w.ended == "timeout":
		var g := Hegemon.goals(w)
		if g.all(func(x): return x.ok):
			out.append("세 칸이 모두 차 있었습니다. 오른쪽의 「해하로 — 끝을 본다」를 누르면 마지막 싸움이 열립니다." if _n(w, "gaixia_lost") == 0
				else "해하는 다시 갈 수 있습니다. 항우의 지침이 높을수록 초의 군사가 힘을 쓰지 못하니, 더 지치게 한 뒤에 부르십시오.")
		if g.size() > 1 and not g[1].ok:
			out.append("한신의 북벌이 늦었습니다(%s). 첫해에 안읍과 정형을 지나야 역하와 임치까지 갈 틈이 납니다." % g[1].now)
		if g.size() > 2 and not g[2].ok:
			out.append("제후의 마음이 모자랐습니다. 「제후에게」에서 땅을 약속하는 데는 할 일이 들지 않습니다.")
		if g.size() > 0 and not g[0].ok:
			out.append("항우의 지침이 모자랐습니다(%s). 이리저리 뛰게 해야 지칩니다 — 「팽월의 유격」과 「거짓 봉화」." % g[0].now)
	if _n(w, "raids") == 0:
		out.append("「팽월의 유격」을 한 번도 쓰지 않았습니다. 할 일이 들지 않고, 누르기 전에 항우가 돌아설지 보여 줍니다." if w.flags.has("pengyue_ally")
			else "팽월을 먼저 얻으십시오. 항우의 뒤를 치게 하면 형양을 치려던 걸음이 돌아섭니다.")
	if _n(w, "s_beacon") == 0:
		out.append("계략 「거짓 봉화」는 항우의 다음 걸음을 다른 성으로 돌립니다. 형양이 위험한 달에 쓰십시오.")
	if _n(w, "starve") > 0:
		out.append("곡식이 떨어진 달이 %d번 있었습니다. 굶은 군사는 성을 지키지 못합니다 — 논밭을 늘리고, 모자라기 전에 사 두십시오." % _n(w, "starve"))
	if _n(w, "b_wall") < 3:
		out.append("지킬 성은 성벽부터 쌓으십시오. 단단한 성은 항우가 비켜 갑니다.")
	if _n(w, "direct") == 0:
		out.append("한 번은 직접 싸워 보십시오. 맡기면 힘대로, 직접 싸우면 읽은 수만큼 이깁니다.")
	out.append("성을 하나 내주는 것도 수입니다. 항우는 이긴 성에서 한 달을 쉬니, 그사이 뒤를 치면 멀리 돌아섭니다.")
	return out


## 다른 임금으로 하는 판(lords.gd)
static func _lords(w: World) -> Array:
	var out := []
	if w.ended == "timeout":
		out.append("%s 땅 %d곳을 차지했습니다. 큰 나라는 자라기 전에 먼저 치고, 그 나라와 싸우는 이웃과는 화친하십시오." % [World.i_ga(String(w.flags.get("tilt_name", "큰 나라"))), Lords.TILT])
	else:
		out.append("임금이 있는 성이 떨어지면 끝납니다. 적이 노리는 땅은 지도에 붉은 화살로 보이고, 막으러 보내는 첫 군사는 할 일이 들지 않습니다.")
	if _n(w, "pacts") < 2:
		out.append("계략 「화친」으로 여섯 달을 벌 수 있습니다. 한 번에 한 나라하고만 싸우는 것이 작은 나라의 길입니다.")
	if _n(w, "starve") > 0:
		out.append("곡식이 떨어진 달이 %d번 있었습니다. 논밭을 늘리고, 모자라기 전에 사 두십시오." % _n(w, "starve"))
	if _n(w, "recruited") < 2:
		out.append("사람을 모으십시오. 사로잡은 장수와 찾아온 손님이 다음 싸움의 부장이 됩니다.")
	if _n(w, "direct") == 0:
		out.append("한 번은 직접 싸워 보십시오. 맡기면 힘대로, 직접 싸우면 읽은 수만큼 이깁니다.")
	return out


## 땅을 얻으면 이기는 판(한중)
static func _plain(w: World) -> Array:
	var out := []
	if w.ended == "timeout":
		var left: Array = (w.rule("goal", {}).get("owns", []) as Array).filter(func(x): return not w.is_mine(x))
		if not left.is_empty():
			out.append("%s 남았습니다. 계략으로 마음을 먼저 흔든 뒤에 치면, 같은 군사로도 이깁니다." % World.i_ga("·".join(PackedStringArray(left.map(func(x): return w.pname(x))))))
	else:
		out.append("떠나기 전에 도읍을 지킬 군사를 남겨 두십시오. 출병 창에서 데려갈 병사의 수를 줄일 수 있습니다.")
	if _n(w, "schemes_ok") + _n(w, "schemes_fail") < 3:
		out.append("계략을 거의 쓰지 않았습니다. 「고향 노래」와 「반간」은 싸우기 전에 적의 힘을 뺍니다.")
	if _n(w, "starve") > 0:
		out.append("곡식이 떨어진 달이 %d번 있었습니다. 논밭을 늘리고, 모자라기 전에 사 두십시오." % _n(w, "starve"))
	if _n(w, "recruited") < 2:
		out.append("사람을 모으십시오. 사로잡은 장수와 객사의 손님이 다음 싸움의 부장이 됩니다.")
	if _n(w, "direct") == 0:
		out.append("한 번은 직접 싸워 보십시오. 맡기면 힘대로, 직접 싸우면 읽은 수만큼 이깁니다.")
	return out
