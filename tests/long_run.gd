extends SceneTree
# 한 판을 화면의 단추만 눌러 끝까지 — 마우스로 진짜 누른다. 중간에 막히는 곳, 눌리지 않는 단추를 찾는다.
#   godot --headless --path . --fixed-fps 30 --script tests/long_run.gd -- --jump map --scenario xingyang --seed 3 --no3d [--calm] [--stop 달수]
# --calm: 꼭 눌러야 하는 것만 누르는 사람(한 달에 몇 번을 눌러야 하는지 잰다). 없으면 아무 단추나 눌러 보는 사람.
# --win-at 달수: 그 달에 이긴 것으로 쳐서 끝맺음 그림자극과 기록 창까지 가 본다.
#   206년에서 시작한 판이면 그 달에 관중을 다 얻은 것으로 치고, 「동벌초」 단추를 눌러 막이 넘어가는 것까지(한 판이 끊기지 않고 3막이 되는지).
#   예전 지도의 저장(--from-save …)이면 「이어지는 이야기」를 눌러 형양의 지도까지.
# --lose-at 달수: 그 달에 진 것으로 쳐서, 기록 창의 「되돌아가기」로 몇 달 전에서 이어 하는지 본다.
# --undo-at 달수: 그 달에 메뉴(≡)를 열어 「지난달로 되돌아가기」를 누르고, 한 달 앞으로 돌아갔는지 본다.
# --each: 누른 단추를 하나하나 적는다(무엇이 손을 잡아먹는지 볼 때).
# --walk 폴더: 누르기 바로 앞의 화면을 한 장씩 남긴다(xvfb-run으로 화면을 띄워서). 글자 시험이 못 보는 것 — 가려진 단추, 넘친 창, 어긋난 말 — 을 눈으로 찾을 때.
# 막히면(모의 90초 동안 달이 그대로) 그때의 창을 적고 종료 코드 1. 직접 싸우는 단추는 누르지 않는다(왕복 시험이 따로 있다).

const NEVER := ["직접", "말을 몰고", "처음 화면", "저장", "불러", "설정", "게임을 끝", "나가 싸운다", "새로 시작", "기록첩", "되돌아"]
const OUT := ["닫", "알겠", "다음", "맡", "그만", "됐", "돌아", "물러", "취소", "아직", "넘긴다", "그러지", "좋다", "보낸다", "듣는다", "맞이한다", "발탁한다", "이길 몫", "말재주", "반갑다"]

var n := 0
var t := 0.0
var m = null
var rng := RandomNumberGenerator.new()
var calm := false
var stop := 999
var lose_at := 0                # --lose-at 달수: 그 달에 진 것으로 쳐서 몇 달 전으로 되돌아가 본다
var back_from := 0
var back_ok := false
var back_t := 0.0
var win_at := 0                 # --win-at 달수: 그 달부터 이긴 것으로 쳐서 끝맺음까지 가 본다
var next_from := ""             # 「이어지는 이야기」를 누른 시대
var undo_at := 0                # --undo-at 달수: 그 달에 메뉴의 「지난달로 되돌아가기」를 누른다
var undo_from := 0
var undone := false
var show_t := 0.0               # 끝맺음 그림자극이 흐른 시간
var play_t := 0.0               # 막과 막 사이의 그림자극이 흐른 시간(지금 것)
var plays: Array = []           # 본 것들 [막, 초]
var acts_seen: Array = []       # 지나온 막
var wait := 0.0                 # 다음에 누를 때까지
var step := 0                   # 0 고르기 · 1 누름 · 2 뗌 · 3 눌렸나 보기
var btn: Button = null
var at := Vector2.ZERO
var hit := [0]
var month := -999999
var since := 0.0                # 이 달이 시작된 때
var clicks := 0
var acts := 0
var log_clicks: Array = []
var log_secs: Array = []
var bad := 0
var dead := {}                  # 눌리지 않은 단추
var trail: Array = []           # 마지막에 누른 것들


func _arg(k: String, d := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _process(delta: float) -> bool:
	n += 1
	if n == 4:
		calm = "--calm" in OS.get_cmdline_user_args()
		stop = int(_arg("--stop", "999"))
		win_at = int(_arg("--win-at", "0"))
		lose_at = int(_arg("--lose-at", "0"))
		undo_at = int(_arg("--undo-at", "0"))
		rng.seed = int(_arg("--seed", "1"))
		m = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		root.add_child(m)
		if _arg("--walk") != "":          # 그래픽 카드가 없는 곳에서는 그리는 데 시간을 다 쓴다: 사진을 찍을 때만 그린다(--fixed-fps와 함께 쓸 것)
			RenderingServer.render_loop_enabled = false
	if m == null:
		return false
	t += delta
	wait -= delta
	var mu = m.get("map_ui")
	if str(m.get("mode")) == "prologue":
		since = t
		var gw = root.get_node("Game").world
		if gw != null and gw.ended == "":
			# 막과 막 사이의 그림자극: 끝나면 저절로 지도로 돌아온다
			if play_t == 0.0:
				print("[한 판] 막 사이의 그림자극 — %s · %d막" % [gw.date_text(), gw.act])
				plays.append([gw.act, 0])
			play_t += delta
			plays[-1][1] = roundi(play_t)
			return _stuck("막 사이의 그림자극이 끝나지 않음") if play_t > 240.0 else false
		# 이긴 판의 끝맺음 그림자극: 흐르는 동안 기다린다(지도로 돌아와 기록 창이 열려야 끝)
		if show_t == 0.0:
			print("[한 판] 끝맺음이 흐름")
		show_t += delta
		return _stuck("끝맺음이 끝나지 않음") if show_t > 240.0 else false
	play_t = 0.0
	if mu == null or not is_instance_valid(mu) or mu.w == null:
		return _stuck("지도가 뜨지 않음") if t > 60.0 else false
	var w = mu.w
	if acts_seen.is_empty() or acts_seen[-1] != w.act:
		acts_seen.append(w.act)
	if back_from != 0 and w.now() < back_from and not back_ok:
		back_ok = true
		print("[한 판] 되돌아감: %s → %s · 끝 \"%s\"" % [World.key_text(back_from), w.date_text(), w.ended])
	if undo_from != 0 and not undone:
		if w.now() != undo_from:
			undone = true
			print("[한 판] 지난달로: %s → %s" % [World.key_text(undo_from), w.date_text()])
			if w.now() != undo_from - 1:
				return _stuck("한 달이 아니라 다른 달로 감")
		elif step == 0:                # 누르는 동작이 끝난 뒤부터 기다린다
			return _stuck("지난달로 되돌아가지 않음") if t - since > 60.0 else false
	if w.now() != month:
		if month > -999999:
			log_clicks.append(clicks)
			log_secs.append(t - since)
		month = w.now()
		since = t
		clicks = 0
		acts = 0 if calm else rng.randi_range(0, 6)
	if next_from != "" and w.scen_id != next_from:
		print("[한 판] 이어지는 이야기: %s → %s · %s · 그림자극 %.0f초 · 지니고 온 것 %s" % [next_from, w.scen_id, w.date_text(), show_t, Encounters.pack(w)])
		if not Encounters.relics_of(w, "hanxin").has("night_sword"):
			return _stuck("보물을 지니고 오지 않음")
		quit(1 if bad > 0 or w.ended != "" else 0)
		return true
	if win_at > 0 and log_clicks.size() >= win_at and w.ended == "":
		if w.scen_id == "xingyang":
			if w.now() > int(w.flags.get("act3", w.now() - 1)):          # 막이 넘어온 판은 형양에서 한 달을 보낸 뒤에
				w.flags["gaixia_won"] = true
		elif not w.old:
			if _to_east(mu, w):
				return false
		else:
			for q in w.scen.goal.owns:
				w.provs[q].owner = w.player
			Encounters.give(w, "hanxin", "night_sword")          # 이어지는 이야기로 지니고 가는지 본다
	if w.ended == "victory" and w.scen.has("epilogue") and show_t == 0.0:
		# 이긴 판은 소식 한 장을 눌러 넘겨야 끝맺음이 흐른다
		if t - since > 60.0:
			return _stuck("이겼는데 끝맺음이 흐르지 않음")
	elif back_from == 0 and lose_at > 0 and log_clicks.size() >= lose_at:
		# 진 판: 기록 창의 「되돌아가기」를 눌러 몇 달 전으로
		if w.ended == "":
			Events.end_game(w, "defeat", "낙양이 떨어졌다.")
			mu._close_dialog()
			mu._pump()
		elif wait <= 0.0 and step == 0 and mu._dlg != null and mu._dlg.find_children("*", "Button", true, false).any(func(b): return b.text == "처음부터 다시"):
			var bs: Array = mu._dlg.find_children("*", "Button", true, false).filter(func(b): return String(b.text).contains("되돌아가기"))
			print("[한 판] 진 판의 되돌아가기 단추 ", bs.map(func(b): return b.text), " · 다음에는 ", Lessons.of(w))
			if bs.is_empty():
				return _stuck("진 판에 되돌아가기 단추가 없음")
			back_from = month
			_click(bs[0])
			return false
	elif w.ended != "" and back_from != 0 and not back_ok:
		if step == 0:
			back_t += delta          # 단추를 눌렀으니 지도가 새로 열릴 때까지
			return _stuck("되돌아가기를 눌러도 되돌아가지 않음") if back_t > 15.0 else false
	elif w.ended != "" and mu._dlg == null:
		if t - since > 30.0:
			return _stuck("끝났는데 기록 창이 열리지 않음")
		return false
	elif w.ended == "victory" and String(w.scen.get("next", "")) != "" and step != 0:
		pass                        # 누르던 것을 마저 누른다
	elif w.ended == "victory" and String(w.scen.get("next", "")) != "":
		# 이긴 판의 기록 창: 「이어지는 이야기」를 눌러 다음 시대로
		if next_from != "":
			return _stuck("「이어지는 이야기」를 눌러도 이어지지 않음") if t - since > 60.0 else false
		if wait > 0.0:
			return false
		var ns: Array = mu._dlg.find_children("*", "Button", true, false).filter(func(b): return String(b.text).contains("이어지는 이야기"))
		if ns.is_empty():
			return _stuck("이긴 판에 「이어지는 이야기」 단추가 없음")
		next_from = w.scen_id
		since = t
		print("[한 판] 기록 창: ", mu._dlg.find_children("*", "Button", true, false).map(func(b): return b.text))
		_click(ns[0])
		return false
	elif w.ended != "" and next_from == "":
		return _done(w)
	if log_clicks.size() >= stop:
		return _done(w)
	if undo_at > 0 and undo_from == 0 and log_clicks.size() >= undo_at and mu.phase == "orders" and mu.pick_mode == "" and step == 0 and wait <= 0.0:
		var all: Array = mu.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())
		var want := "지난달로" if mu._dlg != null else "≡"
		var bs: Array = all.filter(func(b): return String(b.text).contains(want))
		if not bs.is_empty():
			if mu._dlg != null:
				undo_from = month
			_click(bs[0])
			wait = 0.35
			return false
	if t - since > 90.0:
		return _stuck("달이 넘어가지 않음 %s" % w.date_text())
	match step:
		1:
			_mouse(true)
			step = 2
			return false
		2:
			_mouse(false)
			step = 3
			return false
		3:
			step = 0
			if hit[0] == 0 and btn != null:
				var name := _name(btn) if is_instance_valid(btn) else "(사라진 단추)"
				if is_instance_valid(btn) and btn.is_visible_in_tree() and not btn.disabled:
					dead[name] = int(dead.get(name, 0)) + 1
			btn = null
			return false
	if wait > 0.0:
		return false
	wait = 0.35
	_choose(mu)
	return false


## 206년에서 시작한 판을 3막까지: 관중은 얻은 것으로 치고, 「동벌초」 → 「맡긴다」는 진짜로 누른다. 이번에 할 것이 있었으면 true
func _to_east(mu, w) -> bool:
	if step != 0 or wait > 0.0 or mu.phase != "orders" or mu.pick_mode != "":
		return false
	if w.act == 1:
		if mu._dlg != null:
			return false
		mu.acts.demo(2)
		mu.refresh()
		mu._pump()
		print("[한 판] 관중과 낙양을 얻은 것으로 침 → %s · %d막 · 떠날 수 없는 까닭 「%s」" % [w.date_text(), w.act, Acts.march_why(w)])
		wait = 0.35
		return true
	if Acts.march_why(w) != "":
		return false
	var want := "동벌초"
	var where: Node = mu.side
	if mu._dlg != null:
		want = "맡긴다"
		where = mu._dlg
		if not mu._dlg.find_children("*", "Button", true, false).any(func(b): return String(b.text).contains("직접 싸운다 (유방)")):
			return false
	elif mu.sel != "":
		mu._select("")
		wait = 0.35
		return true
	for b in where.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and String(b.text).contains(want):
			_click(b)
			wait = 0.35
			return true
	return false


func _choose(mu) -> void:
	if (mu.gv.con.live() or (calm and mu.gv.con.closing())) and (calm or rng.randf() < 0.9):
		return                      # 겨루는 장면이 흐르는 동안은 본다(여덟 초쯤 뒤에 저절로 끝나고, 끝난 창도 스스로 닫힌다)
	if mu._dlg != null and is_instance_valid(mu._dlg):
		_click(_pick(mu._dlg, clicks > 14 or calm))
		return
	if mu.pick_mode != "":
		if mu.view.targets.is_empty() or clicks > 20 or rng.randf() < 0.2:
			mu._cancel_pick()
		else:
			_tap(root.get_final_transform() * (mu.view.get_global_transform() * Vector2(mu.view.prov_px(mu.view.targets[rng.randi() % mu.view.targets.size()]))))
		return
	if mu.phase != "orders":
		return
	if acts > 0:
		acts -= 1
		if rng.randf() < 0.4:
			var ids: Array = mu.w.provs.keys()
			_tap(root.get_final_transform() * (mu.view.get_global_transform() * Vector2(mu.view.prov_px(ids[rng.randi() % ids.size()]))))
		else:
			_click(_pick(mu.side, false))
		return
	for b in mu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and String(b.text).contains("달을 넘긴다"):
			_click(b)
			return


## 이 칸 안에서 누를 단추 하나
func _pick(where: Node, out: bool) -> Button:
	var all: Array = []
	var good: Array = []
	for b in where.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree() or b.disabled or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var s := _name(b)
		if NEVER.any(func(x: String) -> bool: return s.contains(x)):
			continue
		if calm and s.contains("만나러"):
			continue                    # 꼭 가지 않아도 되는 자리
		all.append(b)
		if OUT.any(func(x: String) -> bool: return s.contains(x)):
			good.append(b)
	if out and not good.is_empty():
		return good[rng.randi() % good.size()]
	return null if all.is_empty() else all[rng.randi() % all.size()]


func _name(b: Button) -> String:
	var s := String(b.text)
	for c in b.find_children("*", "Label", true, false):
		s += " " + String(c.text)
	return s.replace("\n", " ").strip_edges().left(40)


var snaps := 0
func _snap(what: String) -> void:
	var dir := _arg("--walk")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	snaps += 1
	var maps := root.find_children("*", "SubViewport", true, false).filter(func(v): return v.render_target_update_mode != SubViewport.UPDATE_ONCE)
	for v in maps:                  # 지도의 입체는 따로 된 화면에 그린다: 거칠게(글과 단추는 그대로), 찍을 때 한 번만
		v.scaling_3d_scale = 0.3
		v.msaa_3d = Viewport.MSAA_DISABLED
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false, 1.0 / 30.0)          # 평소에는 그리지 않고(위의 _process) 찍을 때만 그린다
	for v in maps:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var im := root.get_texture().get_image()
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	im.save_jpg("%s/%03d.jpg" % [dir, snaps], 0.86)
	print("[사진] %03d %s · %s" % [snaps, World.key_text(month), what])


func _click(b: Button) -> void:
	if b == null:
		return
	_snap(_name(b))
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			p.ensure_control_visible(b)
		p = p.get_parent()
	btn = b
	hit = [0]
	var h := hit
	b.pressed.connect(func() -> void: h[0] += 1, CONNECT_ONE_SHOT)
	at = Vector2(-1, -1)
	step = 1
	clicks += 1
	if "--each" in OS.get_cmdline_user_args():          # 무엇을 눌렀는지 다 적는다: 창 제목 → 단추
		var mu = m.get("map_ui")
		var head := ""
		if mu != null and mu._dlg != null:
			for l in mu._dlg.find_children("*", "Label", true, false):
				if head.length() < 24 and String(l.text) != "":
					head += String(l.text).left(16) + " "
		print("[누름] %s · %s → %s" % [World.key_text(month), head, _name(b).left(18)])
	trail.append(_name(b))
	if trail.size() > 12:
		trail.pop_front()


func _tap(p: Vector2) -> void:
	_snap("땅")
	btn = null
	at = p
	step = 1
	clicks += 1
	trail.append("땅")


func _mouse(on: bool) -> void:
	if btn != null:
		if not is_instance_valid(btn):
			return
		at = root.get_final_transform() * btn.get_global_rect().get_center()
	if on:
		var mo := InputEventMouseMotion.new()
		mo.position = at
		mo.global_position = at
		Input.parse_input_event(mo)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


func _stuck(why: String) -> bool:
	bad += 1
	print("[한 판] 막힘: ", why, " · 마지막에 누른 것 ", trail)
	var mu = m.get("map_ui")
	if mu != null and is_instance_valid(mu):
		print("  창 ", mu._dlg != null, " · 고르기 ", mu.pick_mode, " · 단계 ", mu.phase, " · 단추 ",
			(mu._dlg if mu._dlg != null else mu).find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return _name(b)))
	quit(1)
	return true


func _done(w) -> bool:
	var c := log_clicks.duplicate()
	c.sort()
	var s := 0.0
	for x in log_secs:
		s += x
	var sum := 0
	for x in c:
		sum += x
	if lose_at > 0 and not back_ok or undo_at > 0 and not undone:
		return _stuck("되돌아가지 않음")
	if win_at > 0 and w.start_id == "hanzhong" and not w.old and not (w.act >= 3 and w.scen_id == "xingyang"):
		return _stuck("206년에서 시작한 판이 3막까지 이어지지 않음")
	print("[한 판] 지나온 막 %s · 막 사이의 그림자극 [막, 초] %s" % [acts_seen, plays])
	print("[한 판] %s · %d달 · 끝 \"%s\" · 한 달에 누른 횟수 가운뎃값 %d · 평균 %.1f · 가장 많음 %d · 한 달 평균 %.1f초 · 끝맺음 %.0f초 · 눌리지 않은 단추 %s" % [
		w.start_id, c.size(), w.ended, c[c.size() / 2] if not c.is_empty() else 0, float(sum) / maxf(1.0, c.size()), c[-1] if not c.is_empty() else 0, s / maxf(1.0, log_secs.size()), show_t, dead])
	quit(1 if bad > 0 else 0)
	return true
