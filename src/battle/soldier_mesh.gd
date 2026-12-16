extends RefCounted
## 병사 메시 만들기: 상자 조각으로 병마용 같은 찰갑 병사를 짓는다.
## 부위마다 관절(피벗)과 번호를 CUSTOM0에 넣어 soldier.gdshader가 움직이게 한다.
## kind 0 = 극병(긴 극), 1 = 검방패병, 2 = 장수(갈관·망토, 더 크다)

const LACQUER := Color(0.10, 0.09, 0.08)
const PLATE := Color(0.19, 0.17, 0.15)
const CLOTH := Color(0.21, 0.19, 0.17)
const SKIN := Color(0.66, 0.55, 0.42)
const HAIR := Color(0.10, 0.09, 0.08)
const WOOD := Color(0.36, 0.27, 0.18)
const BRONZE := Color(0.55, 0.45, 0.28)
const STEEL := Color(0.72, 0.72, 0.70)


static func build(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var B0 := Vector4(0, 0, 0, 0)
	var LL := Vector4(-0.11, 0.86, 0.0, 1)
	var RL := Vector4(0.11, 0.86, 0.0, 2)
	var LA := Vector4(-0.29, 1.43, 0.0, 3)
	var RA := Vector4(0.29, 1.43, 0.0, 4)
	# 몸통: 찰갑(띠 세 줄), 편 색 치마, 목도리, 머리, 상투
	box(st, Vector3(0, 1.17, 0), Vector3(0.46, 0.56, 0.28), LACQUER, 0.0, B0)
	for k in 3:
		box(st, Vector3(0, 1.0 + k * 0.15, 0), Vector3(0.48, 0.035, 0.30), PLATE, 0.0, B0)
	box(st, Vector3(0, 0.84, 0), Vector3(0.44, 0.24, 0.27), CLOTH, 1.0, B0)
	box(st, Vector3(0, 1.47, 0.01), Vector3(0.30, 0.07, 0.24), CLOTH, 1.0, B0)
	box(st, Vector3(0, 1.63, 0), Vector3(0.21, 0.24, 0.21), SKIN, 0.0, B0)
	box(st, Vector3(0, 1.755, -0.01), Vector3(0.22, 0.06, 0.22), HAIR, 0.0, B0)
	if kind == 2:
		# 장수: 갈관(꿩 깃 두 개)과 등 뒤 망토
		box(st, Vector3(0, 1.83, 0), Vector3(0.16, 0.12, 0.16), LACQUER, 0.0, B0)
		box(st, Vector3(-0.07, 2.05, -0.05), Vector3(0.03, 0.38, 0.03), HAIR, 0.0, B0)
		box(st, Vector3(0.07, 2.05, -0.05), Vector3(0.03, 0.38, 0.03), HAIR, 0.0, B0)
		box(st, Vector3(0, 1.05, -0.19), Vector3(0.52, 0.86, 0.04), CLOTH, 1.0, B0)
	else:
		box(st, Vector3(0, 1.80, -0.05), Vector3(0.09, 0.09, 0.09), HAIR, 0.0, B0)
	# 다리
	for L in [LL, RL]:
		box(st, Vector3(L.x, 0.46, 0), Vector3(0.15, 0.8, 0.17), CLOTH, 0.0, L)
		box(st, Vector3(L.x, 0.05, 0.05), Vector3(0.15, 0.1, 0.26), HAIR, 0.0, L)
	# 팔
	for A in [LA, RA]:
		box(st, Vector3(A.x, 1.4, 0), Vector3(0.17, 0.12, 0.2), PLATE, 0.0, A)
		box(st, Vector3(A.x, 1.13, 0), Vector3(0.12, 0.56, 0.13), CLOTH, 0.0, A)
		box(st, Vector3(A.x, 0.82, 0.02), Vector3(0.11, 0.1, 0.11), SKIN, 0.0, A)
	if kind == 0:
		# 극: 오른손에서 앞으로 뻗은 긴 자루 + 창날 + 옆날
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(-12.0))
		boxr(st, Vector3(0.29, 0.92, 0.45), Vector3(0.045, 0.045, 2.7), tilt, WOOD, 0.0, RA)
		var tip := Vector3(0.29, 0.92, 0.45) + tilt * Vector3(0, 0, 1.4)
		boxr(st, tip, Vector3(0.025, 0.07, 0.34), tilt, STEEL, 0.0, RA)
		boxr(st, tip + tilt * Vector3(0, 0.1, -0.12), Vector3(0.02, 0.24, 0.06), tilt, STEEL, 0.0, RA)
		boxr(st, tip + tilt * Vector3(0, 0, -0.3), Vector3(0.06, 0.06, 0.12), tilt, Color(0.6, 0.12, 0.1), 1.0, RA)
	elif kind == 1:
		# 검과 방패
		var t2 := Basis(Vector3.RIGHT, deg_to_rad(-25.0))
		boxr(st, Vector3(0.29, 0.86, 0.36), Vector3(0.035, 0.07, 0.78), t2, STEEL, 0.0, RA)
		box(st, Vector3(0.29, 0.83, 0.02), Vector3(0.14, 0.03, 0.06), BRONZE, 0.0, RA)
		box(st, Vector3(-0.38, 1.05, 0.14), Vector3(0.05, 0.74, 0.5), LACQUER, 0.0, LA)
		box(st, Vector3(-0.41, 1.05, 0.14), Vector3(0.02, 0.5, 0.3), CLOTH, 1.0, LA)
	elif kind == 2:
		# 장수의 긴 검
		var t3 := Basis(Vector3.RIGHT, deg_to_rad(-20.0))
		boxr(st, Vector3(0.29, 0.86, 0.5), Vector3(0.04, 0.08, 1.05), t3, STEEL, 0.0, RA)
		box(st, Vector3(0.29, 0.83, 0.02), Vector3(0.18, 0.04, 0.07), BRONZE, 0.0, RA)
	st.generate_tangents()
	return st.commit()


static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, tint: float, piv: Vector4) -> void:
	boxr(st, c, s, Basis(), col, tint, piv)


## 돌린 상자 하나(면마다 법선이 따로)
static func boxr(st: SurfaceTool, c: Vector3, s: Vector3, b: Basis, col: Color, tint: float, piv: Vector4) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	var vc := Color(col.r, col.g, col.b, tint)
	var cu := Color(piv.x, piv.y, piv.z, piv.w)
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var center := n * h
		var uu := u * h
		var vv := v * h
		var p := [center - uu - vv, center + uu - vv, center + uu + vv, center - uu + vv]
		var wn: Vector3 = (b * n).normalized()
		var order := [0, 1, 2, 0, 2, 3]
		# 바깥을 보도록 감는 방향을 맞춘다
		var tri_n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		if tri_n.dot(n) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for k in order:
			st.set_color(vc)
			st.set_custom(0, cu)
			st.set_normal(wn)
			st.set_uv(Vector2(0, 0))
			st.add_vertex(c + b * (p[k] as Vector3))
