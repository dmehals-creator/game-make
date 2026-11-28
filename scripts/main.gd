extends Node3D
## 진행: 입력, 고정 카메라, 방에 들어가기, 떨어진 물건, 효과, 다시 일어나기, 끝

const Shapes = preload("res://scripts/shapes.gd")
const Loot = preload("res://scripts/loot.gd")
const LevelScript = preload("res://scripts/level.gd")
const PlayerScript = preload("res://scripts/player.gd")
const YeoulScript = preload("res://scripts/yeoul.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const BossScript = preload("res://scripts/boss.gd")
const ShotScript = preload("res://scripts/shot.gd")
const HudScript = preload("res://scripts/hud.gd")
const AutotestScript = preload("res://scripts/autotest.gd")
const START_TILE := Vector2i(6, 7)

var last_input := "mouse"
var world: Node3D
var cam: Camera3D
var cam_focus := Vector3.ZERO
var title_t := 0.0
var play_time := 0.0
var checkpoint := Vector3.ZERO
var entered := {}
var nest_wave := false
var chest_open := false
var win_t := 0.0
var drops: Array = []
var hover = null
var hover_ring: MeshInstance3D
var fire_light: OmniLight3D
var fire_mesh: MeshInstance3D
var astar: AStarGrid2D


func _ready() -> void:
    G.main = self
    process_mode = Node.PROCESS_MODE_ALWAYS
    randomize()
    setup_input()
    setup_env()
    cam = Camera3D.new()
    cam.fov = 38.0
    cam.near = 0.5
    cam.far = 220.0
    add_child(cam)
    cam.current = true
    add_child(HudScript.new())
    build_backdrop()
    G.hud.show_title()
    if "--autotest" in OS.get_cmdline_user_args():
        add_child(AutotestScript.new())


# ---------- 입력 ----------
func setup_input() -> void:
    var keys := {
        "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
        "move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
        "attack": [KEY_J, KEY_SPACE, KEY_E], "rope": [KEY_K],
        "slam": [KEY_1], "spin": [KEY_2], "potion": [KEY_Q], "pause": [KEY_ESCAPE, KEY_P],
    }
    var pads := {
        "move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
        "move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
        "attack": [JOY_BUTTON_A], "rope": [JOY_BUTTON_X], "slam": [JOY_BUTTON_Y], "spin": [JOY_BUTTON_B],
        "potion": [JOY_BUTTON_RIGHT_SHOULDER], "pause": [JOY_BUTTON_START],
    }
    var axes := {
        "move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
        "move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
    }
    for a in keys:
        if InputMap.has_action(a):
            InputMap.erase_action(a)
        InputMap.add_action(a, 0.25)
        for k in keys[a]:
            var ev := InputEventKey.new()
            ev.physical_keycode = k
            InputMap.action_add_event(a, ev)
        if pads.has(a):
            for b in pads[a]:
                var jb := InputEventJoypadButton.new()
                jb.button_index = b
                InputMap.action_add_event(a, jb)
        if axes.has(a):
            var jm := InputEventJoypadMotion.new()
            jm.axis = axes[a][0]
            jm.axis_value = axes[a][1]
            InputMap.action_add_event(a, jm)
    var rmb := InputEventMouseButton.new()
    rmb.button_index = MOUSE_BUTTON_RIGHT
    InputMap.action_add_event("rope", rmb)


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        if event.relative.length() > 2.0:
            last_input = "mouse"
    elif event is InputEventMouseButton:
        last_input = "mouse"
    elif event is InputEventJoypadButton:
        last_input = "pad"
    elif event is InputEventJoypadMotion:
        if absf(event.axis_value) > 0.4:
            last_input = "pad"
    elif event is InputEventKey and event.pressed:
        if event.is_action("attack") or event.is_action("rope"):
            last_input = "keys"
        if event.physical_keycode == KEY_F11 and not event.echo:
            var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
            DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
    if G.playing and event.is_action_pressed("pause"):
        set_paused(not get_tree().paused)
        get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
    if not G.playing or get_tree().paused or G.player == null:
        return
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        G.player.on_click(mouse_ground())


func set_paused(on: bool) -> void:
    if not G.playing:
        return
    get_tree().paused = on
    Engine.time_scale = 1.0
    G.hitstop = 0.0
    G.hud.show_pause(on)


# ---------- 빛과 카메라 ----------
func setup_env() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#0B0F0D")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#5A6A61")
    env.ambient_light_energy = 0.6
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = true
    env.glow_intensity = 0.5
    env.fog_enabled = true
    env.fog_light_color = Color("#141B18")
    env.fog_density = 0.006
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var moon := DirectionalLight3D.new()
    moon.light_color = Color("#A9C2B8")
    moon.light_energy = 0.45
    moon.shadow_enabled = true
    moon.rotation_degrees = Vector3(-62.0, -35.0, 0.0)
    add_child(moon)


func cam_yaw_basis() -> Basis:
    return Basis(Vector3.UP, deg_to_rad(G.CAM_YAW))


func update_camera(delta: float, snap := false) -> void:
    var goal := cam_focus
    var yaw := G.CAM_YAW
    if G.playing and G.player != null:
        goal = G.player.global_position
    elif G.player == null:
        yaw += sin(title_t * 0.15) * 8.0
    if snap:
        cam_focus = goal
    else:
        cam_focus = cam_focus.lerp(goal, 1.0 - exp(-8.0 * delta))
    var rot := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(G.CAM_PITCH))
    var pos := cam_focus + rot * Vector3(0, 0, G.CAM_DIST)
    if G.shake > 0.3:
        pos += rot * Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * G.shake * 0.03
        G.shake *= pow(0.86, delta * 60.0)
    else:
        G.shake = 0.0
    cam.global_transform = Transform3D(rot, pos)


## 마우스가 가리키는 땅 위의 점
func mouse_ground() -> Vector3:
    var mp := get_viewport().get_mouse_position()
    var from := cam.project_ray_origin(mp)
    var dir := cam.project_ray_normal(mp)
    var fallback := Vector3.ZERO
    if G.player != null:
        fallback = G.player.global_position
    if dir.y > -0.001:
        return fallback
    return G.flat(from + dir * (-from.y / dir.y))


# ---------- 세상 만들기 ----------
func clear_world() -> void:
    G.playing = false
    get_tree().paused = false
    Engine.time_scale = 1.0
    G.hitstop = 0.0
    G.shake = 0.0
    if world != null:
        remove_child(world)
        world.queue_free()
    world = null
    G.level = null
    G.player = null
    G.yeoul = null
    G.boss = null
    drops.clear()
    hover = null


func new_world() -> void:
    clear_world()
    world = Node3D.new()
    world.name = "World"
    world.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(world)
    var level := LevelScript.new()
    G.level = level
    world.add_child(level)
    build_paths()
    add_decor()


## 처음 화면 뒤에 보이는 야영지
func build_backdrop() -> void:
    new_world()
    cam_focus = G.tile_pos(8, 8)
    update_camera(0.0, true)


func start_game(gender: String, easy: bool) -> void:
    new_world()
    G.reset_run()
    G.gender = gender
    G.easy = easy
    var start := G.tile_pos(START_TILE.x, START_TILE.y)
    var p := PlayerScript.new()
    p.position = start
    G.player = p
    world.add_child(p)
    var y := YeoulScript.new()
    y.position = start + Vector3(-2.0, 0, 1.0)
    G.yeoul = y
    world.add_child(y)
    var b := BossScript.new()
    b.position = G.level.rig_pos + Vector3(13.0, 0, 6.0)
    G.boss = b
    world.add_child(b)
    var tm := TorusMesh.new()
    tm.inner_radius = 0.9
    tm.outer_radius = 1.0
    hover_ring = Shapes.mesh(tm, Shapes.glass(G.COL_EMBER, 0.75))
    hover_ring.visible = false
    world.add_child(hover_ring)
    entered = {}
    nest_wave = false
    chest_open = false
    win_t = 0.0
    play_time = 0.0
    checkpoint = start
    G.playing = true
    G.hud.hide_all()
    update_camera(0.0, true)
    G.say("채석장 아래 갱도. 쇠벌레들이 연장을 갉아 먹고 있다. 여울: “소리 나는 쪽으로 가 보자.”", 6.0)


func to_title() -> void:
    build_backdrop()
    G.hud.show_title()


func add_decor() -> void:
    # 야영지 모닥불
    var c := G.tile_pos(8, 9)
    var wood := Shapes.mat(Color("#5A4128"))
    for i in 3:
        var stick := Shapes.mesh(Shapes.cyl(0.09, 1.1), wood, c + Vector3(0, 0.1, 0))
        stick.rotation_degrees = Vector3(90.0, i * 60.0, 0.0)
        world.add_child(stick)
    fire_mesh = Shapes.mesh(Shapes.sphere(0.32), Shapes.mat(Color("#F0A050"), 0.5, 4.0), c + Vector3(0, 0.35, 0))
    world.add_child(fire_mesh)
    fire_light = OmniLight3D.new()
    fire_light.light_color = Color("#F3A65A")
    fire_light.light_energy = 2.4
    fire_light.omni_range = 13.0
    fire_light.position = c + Vector3(0, 1.4, 0)
    world.add_child(fire_light)
    # 방마다 희미한 빛
    var spots := [
        [G.tile_pos(27, 9), Color("#8FB0A0"), 1.1, 18.0],
        [G.tile_pos(8, 24), Color("#9CB58A"), 1.0, 15.0],
        [G.level.rig_pos + Vector3(-3.0, 0, -2.0), Color("#A9C2B8"), 1.4, 22.0],
        [G.level.rig_pos + Vector3(10.0, 0, 5.0), Color("#C9A878"), 1.0, 20.0],
    ]
    for s in spots:
        var l := OmniLight3D.new()
        l.light_color = s[1]
        l.light_energy = s[2]
        l.omni_range = s[3]
        l.position = s[0] + Vector3(0, 6.0, 0)
        world.add_child(l)


# ---------- 길 찾기 ----------
func build_paths() -> void:
    astar = AStarGrid2D.new()
    astar.region = Rect2i(0, 0, LevelScript.MW, LevelScript.MH)
    astar.cell_size = Vector2(G.TILE, G.TILE)
    astar.offset = Vector2(G.TILE * 0.5, G.TILE * 0.5)
    astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    astar.update()
    for ty in LevelScript.MH:
        for tx in LevelScript.MW:
            if G.level.solid(tx, ty):
                astar.set_point_solid(Vector2i(tx, ty), true)


func tile_of(p: Vector3) -> Vector2i:
    return Vector2i(int(floor(p.x / G.TILE)), int(floor(p.z / G.TILE)))


## 곧장 갈 수 있으면 목표 그대로, 막혀 있으면 길 위에서 보이는 가장 먼 점
func next_waypoint(from: Vector3, to: Vector3) -> Vector3:
    if astar == null or path_clear(from, to, 0.5):
        return to
    var a := tile_of(from)
    var b := tile_of(to)
    if not astar.is_in_boundsv(a) or not astar.is_in_boundsv(b) or astar.is_point_solid(a) or astar.is_point_solid(b):
        return to
    var path := astar.get_point_path(a, b)
    if path.size() < 2:
        return to
    for i in range(mini(path.size() - 1, 8), 0, -1):
        var p := Vector3(path[i].x, 0, path[i].y)
        if path_clear(from, p, 0.5):
            return p
    return Vector3(path[1].x, 0, path[1].y)


func line_clear(a: Vector3, b: Vector3, step := 0.8) -> bool:
    var n := int(ceil(G.flat_dist(a, b) / step))
    for i in range(1, n):
        if G.level.solid_at(a.lerp(b, float(i) / n)):
            return false
    return true


## 몸 너비(r)까지 생각해서 곧장 걸어갈 수 있는지
func path_clear(a: Vector3, b: Vector3, r: float) -> bool:
    var d := G.flat(b - a)
    if d.length() < 0.05:
        return true
    var side := Vector3(-d.z, 0, d.x).normalized() * r
    return line_clear(a, b, 0.5) and line_clear(a + side, b + side, 0.5) and line_clear(a - side, b - side, 0.5)


# ---------- 매 프레임 ----------
func _process(delta: float) -> void:
    var real := delta / maxf(Engine.time_scale, 0.0001)
    if G.hitstop > 0.0:
        G.hitstop -= real
        Engine.time_scale = 0.05 if G.hitstop > 0.0 else 1.0
    if is_instance_valid(fire_light):
        var t := Time.get_ticks_msec() * 0.001
        fire_light.light_energy = 2.2 + sin(t * 13.0) * 0.15 + randf() * 0.25
        fire_mesh.scale = Vector3.ONE * (1.0 + sin(t * 17.0) * 0.08)
    if G.player == null:
        title_t += delta
        update_camera(delta)
        return
    if get_tree().paused:
        return
    update_camera(delta)
    if not G.playing:
        return
    play_time += delta
    room_triggers()
    update_drops(delta)
    update_hover()
    if win_t > 0.0:
        win_t -= delta
        if win_t <= 0.0:
            show_ending()


func update_hover() -> void:
    var P = G.player
    if last_input == "mouse":
        hover = enemy_at(mouse_ground(), 1.1)
    elif P.target != null and typeof(P.target) != TYPE_STRING and is_instance_valid(P.target):
        hover = P.target
    else:
        hover = G.nearest_target(P.global_position, 13.0)
    if hover != null and (not is_instance_valid(hover) or hover.dead or (hover == G.boss and hover.crushed)):
        hover = null
    hover_ring.visible = hover != null
    if hover != null:
        var r: float = hover.radius * 1.25
        hover_ring.global_position = G.flat(hover.global_position) + Vector3(0, 0.06, 0)
        hover_ring.scale = Vector3(r, 1.0, r)


# ---------- 방과 적 ----------
func spawn_at(kind: String, tx: int, ty: int, angry := false) -> void:
    if G.level.solid(tx, ty):
        return
    spawn_enemy(kind, G.tile_pos(tx, ty), angry)


func spawn_enemy(kind: String, pos: Vector3, angry := false) -> void:
    var e := EnemyScript.new()
    e.setup(kind, G.player.lv, angry)
    e.position = G.flat(pos)
    world.add_child(e)


func room_triggers() -> void:
    var P = G.player
    var L = G.level
    var p: Vector3 = P.global_position
    if not entered.has("nest") and L.in_room(p, "nest"):
        entered["nest"] = true
        checkpoint = G.tile_pos(20, 7)
        G.say("쇠벌레 둥지다! 몰려오면 밧줄로 하나씩 낚아라.", 4.5)
        for i in 12:
            spawn_at("bug", randi_range(24, 33), randi_range(3, 14))
        spawn_at("bigbug", 30, 8)
        spawn_at("bigbug", 26, 13)
    if entered.has("nest") and not nest_wave and L.in_room(p, "nest") and G.enemies().size() < 4:
        nest_wave = true
        G.say("벽 틈에서 더 기어 나온다!", 3.0)
        for i in 8:
            spawn_at("bug", randi_range(28, 34), randi_range(2, 4), true)
        spawn_at("spitter", 33, 12, true)
    if not entered.has("side") and L.in_room(p, "side"):
        entered["side"] = true
        checkpoint = G.tile_pos(7, 20)
        G.say("누군가 숨겨 둔 상자가 있다. 침 뱉는 벌레를 조심해.", 4.0)
        for t in [Vector2i(5, 21), Vector2i(12, 21), Vector2i(5, 27), Vector2i(12, 27)]:
            spawn_at("spitter", t.x, t.y)
        for i in 5:
            spawn_at("bug", randi_range(4, 13), randi_range(20, 27))
    if entered.has("side") and not chest_open and G.flat_dist(p, L.chest_pos) < 2.0:
        open_chest()
    if not entered.has("pit") and L.in_room(p, "pit"):
        entered["pit"] = true
        checkpoint = G.tile_pos(30, 22)
        G.boss.start()
        for i in 5:
            spawn_at("bug", randi_range(40, 48), randi_range(30, 36), true)


func open_chest() -> void:
    chest_open = true
    var c: Vector3 = G.level.chest_pos
    G.say("상자를 열었다!", 2.5)
    puff(c, G.COL_BRONZE, 18)
    var chest: Node3D = G.level.chest
    chest.get_child(1).visible = false
    var tw := chest.create_tween()
    tw.tween_property(chest, "scale", Vector3(1.0, 0.55, 1.0), 0.25)
    spawn_drop(c + Vector3(-1.1, 0, 0.6), 2, false)
    spawn_drop(c + Vector3(1.1, 0, 0.6), 1, false)
    spawn_drop(c + Vector3(0, 0, 1.4), 0, false)
    spawn_drop(c + Vector3(1.9, 0, 1.2), 0, true)


# ---------- 떨어진 물건 ----------
func spawn_drop(pos: Vector3, min_rar: int, herb: bool) -> void:
    var d := Node3D.new()
    d.position = G.flat(pos) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.3, 0.3))
    world.add_child(d)
    var info := {"node": d, "t": 0.0, "herb": herb, "item": null}
    if herb:
        d.add_child(Shapes.mesh(Shapes.sphere(0.22), Shapes.mat(G.COL_PATINA, 0.6, 0.8), Vector3(0, 0.3, 0)))
    else:
        var it: Dictionary = Loot.make_item(G.player.lv, min_rar)
        info.item = it
        var c: Color = G.RAR[it.rar].color
        var m: Mesh
        if it.slot == "weapon":
            m = Shapes.box(0.25, 0.25, 0.8)
        elif it.slot == "armor":
            m = Shapes.box(0.62, 0.14, 0.5)
        else:
            m = Shapes.sphere(0.2)
        d.add_child(Shapes.mesh(m, Shapes.mat(c, 0.4, 1.2 if it.rar >= 1 else 0.3), Vector3(0, 0.3, 0)))
        if it.rar >= 1:
            var beam := Shapes.mesh(Shapes.cyl(0.1, 4.0), Shapes.glass(c, 0.22), Vector3(0, 2.0, 0))
            beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            d.add_child(beam)
            var lb := make_label(it.name, c, 34)
            lb.position = Vector3(0, 1.3, 0)
            d.add_child(lb)
    drops.append(info)


func update_drops(delta: float) -> void:
    var P = G.player
    for i in range(drops.size() - 1, -1, -1):
        var d: Dictionary = drops[i]
        d.t += delta
        var n: Node3D = d.node
        var gem: Node3D = n.get_child(0)
        gem.position.y = 0.3 + sin(d.t * 3.0 + n.position.x) * 0.08
        gem.rotation.y += delta * 1.5
        if P.dead_t <= 0.0 and d.t > 0.35 and G.flat_dist(P.global_position, n.position) < 1.4:
            drops.remove_at(i)
            n.queue_free()
            pickup(d)


func pickup(d: Dictionary) -> void:
    var P = G.player
    if d.herb:
        P.herbs = mini(5, P.herbs + 1)
        G.pop(P.global_position, "약초 +1", G.COL_PATINA)
        return
    P.take_item(d.item)


# ---------- 날아가는 것, 겨냥 ----------
func shoot(start: Vector3, target: Vector3, who: String, amount: float) -> void:
    var s := ShotScript.new()
    world.add_child(s)
    s.setup(start, target, who, amount, 11.0 if who == "e" else 16.0)


func enemy_at(p: Vector3, rad: float):
    var best = null
    var bd := INF
    for e in G.enemies():
        if e.dead:
            continue
        var d: float = G.flat_dist(e.global_position, p) - e.radius
        if d < rad and d < bd:
            bd = d
            best = e
    var B = G.boss
    if best == null and B != null and B.active and not B.crushed and G.flat_dist(B.global_position, p) < B.radius + rad:
        return B
    return best


# ---------- 효과 ----------
func make_label(txt: String, color: Color, size: int) -> Label3D:
    var l := Label3D.new()
    l.text = txt
    l.font = G.hud.font_bold
    l.font_size = size
    l.pixel_size = 0.01
    l.outline_size = 12
    l.outline_modulate = Color(0.04, 0.055, 0.05, 0.9)
    l.modulate = color
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.no_depth_test = true
    return l


func pop_text(pos: Vector3, txt: String, color: Color, big: bool) -> void:
    if world == null:
        return
    var l := make_label(txt, color, 72 if big else 50)
    l.position = G.flat(pos) + Vector3(randf_range(-0.3, 0.3), 2.3, 0)
    world.add_child(l)
    var tw := l.create_tween()
    tw.set_parallel(true)
    tw.tween_property(l, "position:y", l.position.y + 1.5, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.5)
    tw.tween_property(l, "outline_modulate:a", 0.0, 0.45).set_delay(0.5)
    tw.chain().tween_callback(l.queue_free)


func ring(pos: Vector3, r: float, color: Color) -> void:
    if world == null:
        return
    var tm := TorusMesh.new()
    tm.inner_radius = 0.9
    tm.outer_radius = 1.0
    var m := Shapes.glass(color, 0.8)
    var mi := Shapes.mesh(tm, m)
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.position = G.flat(pos) + Vector3(0, 0.08, 0)
    mi.scale = Vector3(0.2, 1.0, 0.2)
    world.add_child(mi)
    var tw := mi.create_tween()
    tw.set_parallel(true)
    tw.tween_property(mi, "scale", Vector3(r, 1.0, r), 0.3).set_ease(Tween.EASE_OUT)
    tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
    tw.chain().tween_callback(mi.queue_free)


func puff(pos: Vector3, color: Color, n: int) -> void:
    if world == null:
        return
    var p := CPUParticles3D.new()
    p.one_shot = true
    p.amount = maxi(1, n)
    p.lifetime = 0.6
    p.explosiveness = 0.95
    p.direction = Vector3.UP
    p.spread = 80.0
    p.initial_velocity_min = 2.0
    p.initial_velocity_max = 5.0
    p.gravity = Vector3(0, -6.0, 0)
    p.scale_amount_min = 0.6
    p.scale_amount_max = 1.3
    var sm := SphereMesh.new()
    sm.radius = 0.09
    sm.height = 0.18
    sm.radial_segments = 6
    sm.rings = 3
    p.mesh = sm
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.vertex_color_use_as_albedo = true
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    p.material_override = mat
    var g := Gradient.new()
    g.set_color(0, color)
    g.set_color(1, Color(color.r, color.g, color.b, 0.0))
    p.color_ramp = g
    p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    p.position = G.flat(pos) + Vector3(0, 0.5, 0) + Vector3(0, pos.y, 0)
    world.add_child(p)
    p.emitting = true
    var tw := p.create_tween()
    tw.tween_interval(1.2)
    tw.tween_callback(p.queue_free)


# ---------- 쓰러짐, 끝 ----------
func respawn() -> void:
    var P = G.player
    P.hp = P.max_hp
    P.inv_t = 1.5
    P.global_position = checkpoint
    P.velocity = Vector3.ZERO
    var Y = G.yeoul
    Y.global_position = checkpoint + Vector3(-1.2, 0, 0.4)
    Y.down_t = 0.0
    Y.hp = maxf(Y.hp, Y.max_hp * 0.6)
    Y.body.rotation.z = 0.0
    for e in G.enemies():
        e.aggro = false
        e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.3)
    var B = G.boss
    if B.active and not B.crushed and not B.dropping:
        B.reset_position()
    update_camera(0.0, true)
    G.say("다시 일어났다. 잃은 것은 없다.", 2.7)


func on_boss_crushed() -> void:
    win_t = 3.5


func show_ending() -> void:
    G.playing = false
    hover_ring.visible = false
    G.hud.show_ending(ending_text())


func ending_text() -> String:
    var P = G.player
    var S: Dictionary = G.stats
    var tv := []
    for v in G.VERSES:
        tv.append({"n": v.name, "ok": G.verses_got.has(v.id), "how": v.how})
    tv.append({"n": "한 번도 쓰러지지 않은 이", "ok": S.deaths == 0, "how": "한 번도 쓰러지지 않기"})
    var got := 0
    for v in tv:
        if v.ok:
            got += 1
    var secs := int(round(play_time))
    var h := "[center][font_size=34][color=#D09A58]“돌 하나로 불가사리를 잡은 이, 한돌!”[/color][/font_size][/center]\n"
    h += "[center][color=#9AA59E]덮개돌이 떨어지고 먼지가 걷혔다. 여울이 노래를 시작하고, 갱도 밖 아이들이 따라 부른다.[/color][/center]\n\n"
    h += "[center][color=#63B6A2]여울 · 함께 싸움[/color]      [color=#63B6A2]녹이 합류 · 다음부터 안 쓰는 청동을 먹고 자란다[/color][/center]\n\n"
    h += "[b]몽돌[/b]   레벨 1 → %d · 체력 100 → %d · 힘 10 → %d\n" % [P.lv, int(P.max_hp), int(P.strength)]
    var best = S.best_item
    if best != null:
        h += "[b]가장 좋은 물건[/b]   [color=#%s]%s (%s)[/color]\n" % [G.RAR[best.rar].color.to_html(false), best.name, G.RAR[best.rar].name]
    h += "[b]녹이 먹이[/b]   안 쓰는 물건 %d개\n\n" % S.junk
    h += "[color=#D09A58]「돌 하나로 불가사리를 잡은 이」 · 부풀림[/color]\n"
    for v in tv:
        if v.ok:
            h += "[color=#63B6A2]「%s」 · 참[/color]\n" % v.n
        else:
            h += "[color=#9AA59E]아직 못 부른 소절 · %s · 빈칸[/color]\n" % v.how
    h += "\n[color=#9AA59E]참 소절 %d/%d · 잡은 적 %d · 걸린 시간 %d분 %d초 · 쓰러진 횟수 %d[/color]\n" % [got, tv.size(), S.kills, secs / 60, secs % 60, S.deaths]
    h += "[color=#9AA59E]그런데 왜, 그 짐승은 돌이 떨어지기 전부터 비틀거렸을까?[/color]\n"
    h += "[color=#D09A58]다음 장 · 갈대늪: 소문 속 ‘늪의 마녀’는 누구일까. 새 동료가 기다린다.[/color]"
    return h
