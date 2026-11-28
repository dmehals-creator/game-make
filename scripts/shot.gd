extends Node3D
## 날아가는 것: 침벌레의 침, 여울의 방울 소리

const Shapes = preload("res://scripts/shapes.gd")

var vel := Vector3.ZERO
var who := "e"
var dmg := 8.0
var life := 2.0


func setup(start: Vector3, target: Vector3, from_who: String, amount: float, speed: float) -> void:
    who = from_who
    dmg = amount
    global_position = start
    var to := G.flat(target - start)
    vel = to.normalized() * speed if to.length() > 0.01 else Vector3(0, 0, speed)
    var color: Color = G.COL_PATINA if who == "y" else Color("#7E9A62")
    var mi := Shapes.mesh(Shapes.sphere(0.18 if who == "e" else 0.22), Shapes.mat(color, 0.4, 1.5))
    add_child(mi)


func _physics_process(delta: float) -> void:
    if not G.playing:
        queue_free()
        return
    global_position += vel * delta
    life -= delta
    var ground := G.flat(global_position)
    if life <= 0.0 or G.level.solid_at(ground):
        queue_free()
        return
    if who == "e":
        var P = G.player
        if P.dead_t <= 0.0 and G.flat_dist(P.global_position, ground) < 0.75:
            P.hurt(dmg, global_position)
            queue_free()
            return
        var Y = G.yeoul
        if Y.down_t <= 0.0 and G.flat_dist(Y.global_position, ground) < 0.65:
            Y.hurt(dmg)
            queue_free()
            return
    else:
        for e in G.enemies():
            if not e.dead and G.flat_dist(e.global_position, ground) < e.radius + 0.3:
                e.hit(int(dmg), vel.normalized(), 0.0, G.COL_PATINA, false)
                queue_free()
                return
