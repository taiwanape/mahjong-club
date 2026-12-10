extends Control
## 主選單封面:巷口熱炒店、三位角色的半身像、輕微視差與窗光裡的浮塵。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")
const BG := preload("res://art/tw/room.webp")

var _t := 0.0
var _m := Vector2.ZERO
var _dots := []


func _ready() -> void:
	size = Vector2(1280, 720)
	for i in 36:
		_dots.append([Vector2(randf() * 1280, randf() * 720), randf_range(0.8, 2.2), randf_range(3, 9), randf() * TAU])


func _process(d: float) -> void:
	_t += d
	_m = _m.lerp((get_local_mouse_position() - size / 2).clamp(-size / 2, size / 2) / size, 1 - exp(-d * 4))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(BG, Rect2(Vector2(-24, -14) - _m * 18, Vector2(1328, 748)), false, Color(0.62, 0.58, 0.55))
	# 三位角色:對家在中間後面,左右兩位在前;下緣切在畫面底部
	for e: Array in [[2, 250.0, 120.0, 400.0, 0.0], [3, 10.0, 210.0, 420.0, 1.3], [1, 450.0, 210.0, 420.0, 2.6]]:
		var s: int = e[0]
		var o := Cast.cutout(s, Cast.level(s))
		var src: Rect2 = o[1]
		var w: float = e[3]
		var p := Vector2(e[1] - _m.x * (26 if s != 2 else 14), e[2] + sin(_t * 1.1 + e[4]) * 2.0)
		var h := minf(w * src.size.y / src.size.x, 720 - p.y)
		draw_texture_rect_region(o[0], Rect2(p, Vector2(w, h)), Rect2(src.position, Vector2(src.size.x, h * src.size.x / w)), Color(0.84, 0.82, 0.8))
	# 右側暖色紙幕與底部漸層
	var paper := Color("fff4e2")
	draw_polygon(PackedVector2Array([Vector2(760, 0), Vector2(960, 0), Vector2(960, 720), Vector2(760, 720)]), PackedColorArray([Color(paper, 0), Color(paper, 0.72), Color(paper, 0.72), Color(paper, 0)]))
	draw_rect(Rect2(960, 0, 320, 720), Color(paper, 0.72))
	var wine := Color("0e1a14")
	draw_polygon(PackedVector2Array([Vector2(0, 600), Vector2(1280, 600), Vector2(1280, 720), Vector2(0, 720)]), PackedColorArray([Color(wine, 0), Color(wine, 0), Color(wine, 0.55), Color(wine, 0.55)]))
	for e: Array in _dots:
		var y := fposmod(e[0].y - _t * e[2], 720.0)
		var a := 0.25 + 0.2 * sin(_t * 2 + e[3])
		draw_circle(Vector2(e[0].x + sin(_t * 0.6 + e[3]) * 14, y), e[1], Color(1, 0.95, 0.8, a), true, -1, true)
	# 標題
	var f := Art.tile_font()
	var x := 820.0
	draw_style_box(Art.card(Color("1b3a2b"), Color("e8bb79"), 14, 2), Rect2(x + 126, 52, 80, 80))
	draw_string(f, Vector2(x + 126, 112), "雀", HORIZONTAL_ALIGNMENT_CENTER, 80, 54, Art.UI_GOLD)
	draw_string_outline(f, Vector2(x, 222), "夜雀麻將", HORIZONTAL_ALIGNMENT_CENTER, 332, 78, 12, Color("fff4e2"))
	draw_string(f, Vector2(x, 222), "夜雀麻將", HORIZONTAL_ALIGNMENT_CENTER, 332, 78, Color("1b3a2b"))
	draw_string(Art.ui_font(), Vector2(x, 266), "巷 口 熱 炒 店  ·  台 灣 十 六 張", HORIZONTAL_ALIGNMENT_CENTER, 332, 20, Color("5e3a20"))
