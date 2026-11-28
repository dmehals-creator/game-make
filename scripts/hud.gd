extends CanvasLayer
## 화면 표시. 싸우는 동안의 표시는 직접 그리고, 처음·멈춤·끝 화면은 버튼이 있는 판으로 만든다.

const Loot = preload("res://scripts/loot.gd")
const PANEL := Color(0.055, 0.075, 0.067, 0.88)
const LINE := Color("#3A463F")
const DARK := Color("#0E1311")

var font: Font
var font_bold: Font
var font_display: Font
var theme_ui: Theme
var canvas: Control
var panel_sb: StyleBoxFlat
var title_box: Control
var pause_box: Control
var end_box: Control
var end_text: RichTextLabel
var start_btn: Button
var resume_btn: Button
var again_btn: Button
var pick_gender := "f"
var pick_easy := false
var msg := {}
var banners: Array = []
var card = null


func _ready() -> void:
    G.hud = self
    layer = 10
    process_mode = Node.PROCESS_MODE_ALWAYS
    font = load("res://fonts/NanumGothic-Regular.ttf")
    font_bold = load("res://fonts/NanumGothic-Bold.ttf")
    font_display = load("res://fonts/SongMyung-Regular.ttf")
    panel_sb = StyleBoxFlat.new()
    panel_sb.bg_color = PANEL
    panel_sb.set_corner_radius_all(12)
    theme_ui = make_theme()
    canvas = Control.new()
    canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
    canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.draw.connect(draw_hud)
    add_child(canvas)
    build_title()
    build_pause()
    build_end()


func _process(delta: float) -> void:
    if not get_tree().paused:
        if not msg.is_empty():
            msg.t += delta
            if msg.t >= msg.life:
                msg = {}
        if banners.size() > 0:
            banners[0].t += delta
            if banners[0].t >= banners[0].life:
                banners.pop_front()
        if card != null:
            card.t += delta
            if card.t >= card.life:
                card = null
    canvas.queue_redraw()


# ---------- 다른 곳에서 부르는 것 ----------
func say(t: String, sec := 4.0) -> void:
    msg = {"text": t, "t": 0.0, "life": sec}


func banner(t: String, sub := "", color := Color("#D09A58")) -> void:
    banners.append({"title": t, "sub": sub, "color": color, "t": 0.0, "life": 3.4})
    if banners.size() > 4:
        banners.pop_front()


func loot_card(it: Dictionary, better: bool) -> void:
    card = {"item": it, "better": better, "t": 0.0, "life": 5.0}


func hide_all() -> void:
    for b in [title_box, pause_box, end_box]:
        b.visible = false
    msg = {}
    banners.clear()
    card = null
    var f := get_viewport().gui_get_focus_owner()
    if f != null:
        f.release_focus()


func show_title() -> void:
    hide_all()
    title_box.visible = true
    start_btn.grab_focus()


func show_pause(on: bool) -> void:
    pause_box.visible = on
    if on:
        resume_btn.grab_focus()
    else:
        var f := get_viewport().gui_get_focus_owner()
        if f != null:
            f.release_focus()


func show_ending(text: String) -> void:
    msg = {}
    banners.clear()
    card = null
    end_text.text = text
    end_box.visible = true
    again_btn.grab_focus()


# ---------- 판 만들기 ----------
func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font = font
    th.default_font_size = 20
    th.set_color("font_color", "Label", G.COL_INK)
    var pn := sb(Color(0.055, 0.075, 0.067, 0.95), 18, LINE, 1)
    pn.set_content_margin_all(40)
    th.set_stylebox("panel", "PanelContainer", pn)
    var bn := sb(Color("#1C2622"), 24, LINE, 1)
    var bh := sb(Color("#26332D"), 24, Color("#55665C"), 1)
    var bp := sb(G.COL_PATINA, 24, G.COL_PATINA, 1)
    var bf := sb(Color(0, 0, 0, 0), 24, G.COL_BRONZE, 3)
    bf.draw_center = false
    for s in [bn, bh, bp]:
        s.content_margin_left = 24
        s.content_margin_right = 24
        s.content_margin_top = 10
        s.content_margin_bottom = 10
    th.set_stylebox("normal", "Button", bn)
    th.set_stylebox("hover", "Button", bh)
    th.set_stylebox("pressed", "Button", bp)
    th.set_stylebox("hover_pressed", "Button", bp)
    th.set_stylebox("focus", "Button", bf)
    th.set_color("font_color", "Button", G.COL_INK)
    th.set_color("font_hover_color", "Button", G.COL_INK)
    th.set_color("font_focus_color", "Button", G.COL_INK)
    th.set_color("font_pressed_color", "Button", DARK)
    th.set_color("font_hover_pressed_color", "Button", DARK)
    th.set_font_size("font_size", "Button", 20)
    th.set_font("normal_font", "RichTextLabel", font)
    th.set_font("bold_font", "RichTextLabel", font_bold)
    th.set_font_size("normal_font_size", "RichTextLabel", 20)
    th.set_font_size("bold_font_size", "RichTextLabel", 20)
    th.set_color("default_color", "RichTextLabel", G.COL_INK)
    return th


func sb(bg: Color, radius: int, border: Color, width: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.set_corner_radius_all(radius)
    s.border_color = border
    s.set_border_width_all(width)
    return s


## 화면 가운데 판 하나. 돌려주는 것: {"root": 덮개, "box": 세로 줄}
func center_panel(width: float) -> Dictionary:
    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.theme = theme_ui
    root.visible = false
    add_child(root)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.045, 0.04, 0.55)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.add_child(dim)
    var cc := CenterContainer.new()
    cc.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.add_child(cc)
    var pc := PanelContainer.new()
    pc.custom_minimum_size = Vector2(width, 0)
    cc.add_child(pc)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 16)
    pc.add_child(v)
    return {"root": root, "box": v}


func label(text: String, size: int, color: Color, f: Font = null) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    if f != null:
        l.add_theme_font_override("font", f)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l


func button(text: String, big := false) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_ALL
    if big:
        b.custom_minimum_size = Vector2(240, 60)
        b.add_theme_font_size_override("font_size", 24)
        b.add_theme_font_override("font", font_bold)
    else:
        b.custom_minimum_size = Vector2(170, 48)
    return b


func pick_row(caption: String, a: String, b: String, a_on: bool, on_pick: Callable) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 12)
    var cap := label(caption, 20, G.COL_MUTED)
    cap.custom_minimum_size = Vector2(90, 0)
    row.add_child(cap)
    var group := ButtonGroup.new()
    var i := 0
    for t in [a, b]:
        var btn := button(t)
        btn.toggle_mode = true
        btn.button_group = group
        btn.button_pressed = (i == 0) == a_on
        btn.pressed.connect(on_pick.bind(i))
        row.add_child(btn)
        i += 1
    return row


func build_title() -> void:
    var p := center_panel(860)
    title_box = p.root
    var v: VBoxContainer = p.box
    v.add_child(label("한돌", 88, G.COL_INK, font_display))
    v.add_child(label("HANDOL · 실시간 전투 시험판 · 채석장 갱도 · 약 10분", 20, G.COL_MUTED))
    v.add_child(pick_row("주인공", "여성 몽돌", "남성 몽돌", true, func(i: int) -> void: pick_gender = "f" if i == 0 else "m"))
    v.add_child(pick_row("난이도", "편하게", "보통", false, func(i: int) -> void: pick_easy = i == 0))
    var keys := "키보드·마우스: WASD 이동 · 왼쪽 클릭 망치(땅을 누르면 그쪽으로 걸어감) · 오른쪽 클릭 밧줄\n"
    keys += "1 땅 내려찍기 · 2 휘감아 던지기 · Q 약초 · 키보드만 쓸 때는 J 망치 · K 밧줄 · Esc 멈춤\n"
    keys += "패드(스팀덱): 왼쪽 스틱 이동 · A 망치 · X 밧줄 · Y 내려찍기 · B 휘감기 · RB 약초 · Start 멈춤"
    v.add_child(label(keys, 17, G.COL_MUTED))
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    start_btn = button("시작", true)
    start_btn.pressed.connect(func() -> void: G.main.start_game(pick_gender, pick_easy))
    row.add_child(start_btn)
    v.add_child(row)


func build_pause() -> void:
    var p := center_panel(520)
    pause_box = p.root
    var v: VBoxContainer = p.box
    v.add_child(label("멈춤", 56, G.COL_INK, font_display))
    v.add_child(label("Esc · Start로 이어 합니다", 18, G.COL_MUTED))
    resume_btn = button("이어 하기", true)
    resume_btn.pressed.connect(func() -> void: G.main.set_paused(false))
    var quit_btn := button("처음 화면으로")
    quit_btn.pressed.connect(func() -> void: G.main.to_title())
    for b in [resume_btn, quit_btn]:
        var row := HBoxContainer.new()
        row.alignment = BoxContainer.ALIGNMENT_CENTER
        row.add_child(b)
        v.add_child(row)


func build_end() -> void:
    var p := center_panel(900)
    end_box = p.root
    var v: VBoxContainer = p.box
    end_text = RichTextLabel.new()
    end_text.bbcode_enabled = true
    end_text.fit_content = true
    end_text.scroll_active = false
    end_text.custom_minimum_size = Vector2(820, 0)
    v.add_child(end_text)
    var ask := label("느낀 점을 알려 주세요: 망치·밧줄 손맛, 물건 줍는 재미, 레벨 오르는 느낌, 여울과 함께 싸우는 느낌, 불가사리 난이도.", 16, G.COL_MUTED)
    v.add_child(ask)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    again_btn = button("다시 하기", true)
    again_btn.pressed.connect(func() -> void: G.main.to_title())
    row.add_child(again_btn)
    v.add_child(row)


# ---------- 그리기 도우미 ----------
func panel(r: Rect2, alpha := 1.0, border := Color(0, 0, 0, 0)) -> void:
    panel_sb.bg_color = Color(PANEL.r, PANEL.g, PANEL.b, PANEL.a * alpha)
    if border.a > 0.0:
        panel_sb.border_color = Color(border.r, border.g, border.b, border.a * alpha)
        panel_sb.set_border_width_all(2)
    else:
        panel_sb.set_border_width_all(0)
    panel_sb.draw(canvas.get_canvas_item(), r)


func text(pos: Vector2, s: String, size: int, c: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, f: Font = null, outline := 0) -> void:
    var fo: Font = f
    if fo == null:
        fo = font_bold if bold else font
    if outline > 0:
        canvas.draw_string_outline(fo, pos, s, align, width, size, outline, Color(0.03, 0.045, 0.04, 0.9 * c.a))
    canvas.draw_string(fo, pos, s, align, width, size, c)


func bar(x: float, y: float, w: float, h: float, v: float, c: Color) -> void:
    canvas.draw_rect(Rect2(x, y, w, h), Color(0.6, 0.65, 0.62, 0.22))
    canvas.draw_rect(Rect2(x, y, w * clampf(v, 0.0, 1.0), h), c)


func wrap_text(s: String, max_w: float, size: int) -> PackedStringArray:
    var out := PackedStringArray()
    for para in s.split("\n"):
        var cur := ""
        for w in para.split(" "):
            var t: String = w if cur == "" else cur + " " + w
            if cur != "" and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
                out.append(cur)
                cur = w
            else:
                cur = t
        out.append(cur)
    return out


func text_w(s: String, size: int, bold := false, f: Font = null) -> float:
    var fo: Font = f
    if fo == null:
        fo = font_bold if bold else font
    return fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## 너비를 넘으면 뒤를 잘라 …을 붙인다
func fit(s: String, size: int, max_w: float, bold := true) -> String:
    if text_w(s, size, bold) <= max_w:
        return s
    var t := s
    while t.length() > 1 and text_w(t + "…", size, bold) > max_w:
        t = t.left(t.length() - 1)
    return t + "…"


# ---------- 싸우는 동안의 표시 ----------
func draw_hud() -> void:
    if G.player == null or not G.playing:
        return
    var P = G.player
    var Y = G.yeoul
    var B = G.boss
    var S := canvas.size
    var pad: bool = G.main.last_input == "pad"
    # 동료와 장비 (왼쪽 위)
    panel(Rect2(20, 20, 300, 72))
    var yd: bool = Y.down_t > 0.0
    text(Vector2(38, 50), "여울" + (" · 숨 고르는 중" if yd else " · 동료"), 21, G.COL_MUTED if yd else G.COL_INK, true)
    bar(38, 64, 264, 10, Y.hp / Y.max_hp, G.COL_PATINA)
    var ey := 126.0
    for s in ["weapon", "armor", "trinket"]:
        var it = P.gear[s]
        text(Vector2(26, ey), Loot.SLOT_NAME[s], 19, G.COL_MUTED, false, HORIZONTAL_ALIGNMENT_LEFT, -1.0, null, 6)
        var nm: String = "(없음)" if it == null else fit(it.name, 19, 280.0)
        var col: Color = G.COL_MUTED if it == null else G.RAR[it.rar].color
        text(Vector2(100, ey), nm, 19, col, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, null, 6)
        ey += 30.0
    # 몽돌 (왼쪽 아래)
    var hx := 30.0
    var hy := S.y - 124.0
    panel(Rect2(hx - 10, hy - 18, 454, 112))
    text(Vector2(hx + 6, hy + 10), "몽돌 · 레벨 %d" % P.lv, 21, G.COL_MUTED, true)
    var low: bool = P.hp < P.max_hp * 0.3
    text(Vector2(hx + 6, hy + 10), "%d / %d" % [ceili(P.hp), int(P.max_hp)], 21, G.COL_EMBER if low else G.COL_INK, true, HORIZONTAL_ALIGNMENT_RIGHT, 418.0)
    bar(hx + 6, hy + 24, 418, 20, P.hp / P.max_hp, G.COL_EMBER if low else G.COL_PATINA)
    var e0: int = G.EXP_LV[P.lv]
    var e1: int = e0 + 1
    if P.lv + 1 < G.EXP_LV.size():
        e1 = G.EXP_LV[P.lv + 1]
    bar(hx + 6, hy + 54, 418, 8, float(P.xp - e0) / float(e1 - e0), G.COL_BRONZE)
    text(Vector2(hx + 6, hy + 84), "경험치 · 다음 레벨까지 %d" % maxi(0, e1 - P.xp), 17, G.COL_MUTED)
    # 기술 (가운데 아래)
    var sk := [
        {"n": "망치", "k": "A" if pad else "클릭 · J", "cd": P.atk_cd, "max": P.atk_interval(), "on": true, "lock": ""},
        {"n": "밧줄", "k": "X" if pad else "우클릭 · K", "cd": P.rope_cd, "max": P.rope_cooldown(), "on": true, "lock": ""},
        {"n": "내려찍기", "k": "Y" if pad else "1", "cd": P.slam_cd, "max": 6.0, "on": P.has_skill("slam"), "lock": "레벨 2"},
        {"n": "휘감기", "k": "B" if pad else "2", "cd": P.spin_cd, "max": 9.0, "on": P.has_skill("spin"), "lock": "레벨 3"},
        {"n": "약초 ×%d" % P.herbs, "k": "RB" if pad else "Q", "cd": 0.0, "max": 1.0, "on": P.herbs > 0, "lock": "약초 ×0"},
    ]
    var sw := 140.0
    var sx := S.x * 0.5 - sk.size() * sw * 0.5 + 100.0
    for i in sk.size():
        var s: Dictionary = sk[i]
        var r := Rect2(sx + i * sw + 5, S.y - 106, sw - 10, 86)
        var ready: bool = s.on and s.cd <= 0.0
        panel(r, 1.0, G.COL_BRONZE if ready else LINE)
        text(Vector2(r.position.x, r.position.y + 40), s.n if s.on else s.lock, 21, G.COL_INK if s.on else G.COL_MUTED, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
        text(Vector2(r.position.x, r.position.y + 70), s.k, 16, G.COL_MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
        if s.on and s.cd > 0.0:
            var h: float = r.size.y * minf(1.0, s.cd / s.max)
            canvas.draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), Color(0, 0, 0, 0.55))
    # 불가사리 (가운데 위)
    var top := 24.0
    if B != null and B.active and not B.crushed:
        var bw := 560.0
        var bx := S.x * 0.5 - bw * 0.5
        var down: bool = B.state == "down"
        var inside: bool = B.in_shadow()
        panel(Rect2(bx - 20, top - 4, bw + 40, 96))
        text(Vector2(bx, top + 26), "불가사리", 23, G.COL_INK, true)
        text(Vector2(bx + text_w("불가사리", 23, true) + 14, top + 26), "죽지 않음", 18, G.COL_EMBER, true)
        text(Vector2(bx, top + 26), "그림자 안" if inside else "그림자 밖", 18, G.COL_PATINA if inside else G.COL_MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT, bw)
        var v: float = B.down_t / B.down_max if down else B.topple / 100.0
        bar(bx, top + 40, bw, 14, v, G.COL_PATINA if down else G.COL_BRONZE)
        text(Vector2(bx, top + 78), "넘어짐 · 일어나기까지" if down else "넘어뜨리기 · 밧줄과 망치로", 17, G.COL_MUTED)
        top += 110.0
    # 겨냥한 적
    var hv = G.main.hover
    if hv != null and is_instance_valid(hv) and hv != B and not hv.dead:
        var tw := 360.0
        var tx := S.x * 0.5 - tw * 0.5
        panel(Rect2(tx - 14, top - 2, tw + 28, 56))
        text(Vector2(tx, top + 22), hv.title, 19, G.COL_INK, true, HORIZONTAL_ALIGNMENT_CENTER, tw)
        bar(tx, top + 34, tw, 10, hv.hp / hv.max_hp, G.COL_EMBER)
        top += 68.0
    # 말 한마디
    if not msg.is_empty():
        var a := minf(1.0, minf((msg.life - msg.t) / 0.35, msg.t / 0.15))
        var lines := wrap_text(msg.text, 740.0, 25)
        var lw := 0.0
        for l in lines:
            lw = maxf(lw, text_w(l, 25, true))
        var w := lw + 64.0
        var h := 26.0 + lines.size() * 38.0
        var y0 := top + 6.0
        panel(Rect2(S.x * 0.5 - w * 0.5, y0, w, h), a)
        for i in lines.size():
            text(Vector2(S.x * 0.5 - w * 0.5, y0 + 40.0 + i * 38.0), lines[i], 25, Color(G.COL_INK, a), true, HORIZONTAL_ALIGNMENT_CENTER, w)
    # 큰 알림
    if banners.size() > 0:
        var bn: Dictionary = banners[0]
        var a2 := minf(1.0, minf(bn.t / 0.17, (bn.life - bn.t) / 0.4))
        var by := S.y * 0.37
        var ts := 54
        var tw0 := text_w(bn.title, ts, false, font_display)
        if tw0 > 680.0:
            ts = maxi(30, int(54.0 * 680.0 / tw0))
        text(Vector2(0, by), bn.title, ts, Color(bn.color, a2), false, HORIZONTAL_ALIGNMENT_CENTER, S.x, font_display, 12)
        if bn.sub != "":
            text(Vector2(0, by + 48), bn.sub, 25, Color(G.COL_INK, a2), true, HORIZONTAL_ALIGNMENT_CENTER, S.x, null, 8)
    # 주운 물건
    if card != null:
        draw_card(S, top)
    # 쓰러짐
    if P.dead_t > 0.0:
        canvas.draw_rect(Rect2(Vector2.ZERO, S), Color(0.04, 0.055, 0.05, 0.5))
        text(Vector2(0, S.y * 0.5), "쓰러졌다…", 58, G.COL_INK, false, HORIZONTAL_ALIGNMENT_CENTER, S.x, font_display, 10)


func draw_card(S: Vector2, top: float) -> void:
    var it: Dictionary = card.item
    var a := minf(1.0, (card.life - card.t) / 0.5)
    var rc: Color = G.RAR[it.rar].color
    var cw := 410.0
    var x0 := S.x - cw - 24.0
    var y0 := maxf(top, 150.0) + 40.0
    var name_lines := wrap_text(it.name, cw - 40.0, 23)
    var stat_lines: Array = Loot.lines(it)
    var note_lines := PackedStringArray()
    if it.note != "":
        note_lines = wrap_text(it.note, cw - 40.0, 18)
    var h := 92.0 + name_lines.size() * 32.0 + stat_lines.size() * 29.0 + note_lines.size() * 26.0
    panel(Rect2(x0, y0, cw, h), a, rc)
    var x := x0 + 20.0
    text(Vector2(x, y0 + 30), "%s · %s" % [G.RAR[it.rar].name, Loot.SLOT_NAME[it.slot]], 17, Color(rc, a), true)
    var y := y0 + 64.0
    for l in name_lines:
        text(Vector2(x, y), l, 23, Color(rc, a), true)
        y += 32.0
    for l in stat_lines:
        text(Vector2(x, y), l, 20, Color(G.COL_INK, a))
        y += 29.0
    for l in note_lines:
        text(Vector2(x, y), l, 18, Color(G.COL_MUTED, a))
        y += 26.0
    var foot := "장착했다 · 지금보다 나음" if card.better else "지금 것이 낫다 · 녹이에게 줄 먹이로 챙김"
    text(Vector2(x, y + 8), foot, 18, Color(G.COL_PATINA if card.better else G.COL_MUTED, a), true)
