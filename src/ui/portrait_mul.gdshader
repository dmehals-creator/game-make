// 뒤의 종이에 곱하기로 얹는 그림: 창 안의 큰 그림(종이색이 어긋난 네모가 보이지 않게)
shader_type canvas_item;
render_mode blend_mul;
#define MUL
#include "res://src/ui/portrait.gdshaderinc"
