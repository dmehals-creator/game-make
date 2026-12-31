extends RefCounted
## 바깥 붓선(12/31, M4-10): outline.gdshader의 재질과, 모난 물건(칼 · 창 · 장식)에 선이 끊기지 않게 모서리를 둥글린 겉껍질.

static var _shell := {}


## resting: 정점에 쉬는 자세의 자리(CUSTOM0)가 있는가 — 뼈로 움직이는 몸은 켜야 붓의 눌림이 몸을 따라 어른거리지 않는다
static func brush(resting := true, wide := 0.0052) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/outline.gdshader")
	m.set_shader_parameter("resting", resting)
	m.set_shader_parameter("wide_m", wide)
	return m


## 같은 자리에 겹친 정점의 바깥쪽을 하나로 모은 겉껍질. 날처럼 얇고 모난 것은 이래야 옆으로도 선이 선다
static func shell(m: Mesh) -> ArrayMesh:
	if _shell.has(m):
		return _shell[m]
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var sum := {}
		for i in v.size():
			var k := (v[i] * 4000.0).round()
			sum[k] = (sum.get(k, Vector3.ZERO) as Vector3) + n[i]
		var r := PackedVector3Array()
		r.resize(v.size())
		for i in v.size():
			var q: Vector3 = sum[(v[i] * 4000.0).round()]
			r[i] = q.normalized() if q.length_squared() > 0.0001 else n[i]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = r
		arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shell[m] = out
	return out


## 물건 하나에 붓선을 두른다(뼈 없이 붙은 것)
static func round_off(mi: MeshInstance3D, wide := 0.0040) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = shell(mi.mesh)
	o.material_override = brush(false, wide)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(o)
	return o
