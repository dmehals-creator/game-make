// 백성(천하 지도의 거리). 본문은 folk.gdshaderinc
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#define FOLK_MAP
#include "res://src/render/folk.gdshaderinc"
