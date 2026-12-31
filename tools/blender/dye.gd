extends RefCounted
## 빛깔만 갈아입히기(12/31, M4-10): 같은 몸에 다른 나라의 색을 입혀 견주어 볼 때 쓴다.
## 표는 {"사람": {"cloth" · "armor" · "trim" · "cape" · "lining" · "hem": "#rrggbb", "wear": {"tie" · "collar" · "sash" …}}}


static func put(look: Dictionary, d: Dictionary) -> void:
	for k in d:
		if k == "wear":
			look["wear"] = (look.get("wear", {}) as Dictionary).duplicate()
			(look["wear"] as Dictionary).merge(d.wear, true)
		else:
			look[k] = Color(String(d[k]))


static func table(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
