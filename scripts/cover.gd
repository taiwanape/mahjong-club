extends Control
## 主選單封面:頂樓泳池實景、三位角色坐在桌邊、輕微視差與水面光點。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")
const BG := preload("res://art/rooftop/terrace.webp")
## 背景圖裡牌桌遠端桌框的上緣(原圖像素,圖高 941)
const RAIL := 392.0

var _t := 0.0
var _m := Vector2.ZERO
var _dots := []


func _ready() -> void:
	size = Vector2(1280, 720)
	for i in 40:
		_dots.append([Vector2(randf() * 1280, randf() * 720), randf_range(0.8, 2.4), randf_range(4, 14), randf() * TAU])


func _process(d: float) -> void:
	_t += d
	_m = _m.lerp((get_local_mouse_position() - size / 2).clamp(-size / 2, size / 2) / size, 1 - exp(-d * 4))
	queue_redraw()


func _draw() -> void:
	var bg := Rect2(Vector2(-24, -14) - _m * 18, Vector2(1328, 748))
	var tint := Color(0.82, 0.78, 0.74)
	draw_texture_rect(BG, bg, false, tint)
	# 三位角色坐在背景牌桌的遠端:前臂(圖高 80%)搭在桌框上,
	# 桌框以下再把背景蓋回來,下半身就自然藏在桌子後面。
	var rail := bg.position.y + RAIL * bg.size.y / BG.get_height()
	for e: Array in [[2, 330.0, 380.0], [3, 140.0, 400.0], [1, 470.0, 400.0]]:
		var s: int = e[0]
		var tex := Cast.seat_art(s, Cast.level(s))
		var w: float = e[2]
		var h: float = w * tex.get_height() / tex.get_width()
		var p := Vector2(e[1] - _m.x * 18, rail + 6 - h * 0.8 + sin(_t * 1.1 + s) * 1.5)
		draw_texture_rect(tex, Rect2(p, Vector2(w, h)), false)
	var cut := Rect2(0, RAIL, BG.get_width(), BG.get_height() - RAIL)
	draw_texture_rect_region(BG, Rect2(bg.position.x, rail, bg.size.x, bg.end.y - rail), cut, tint)
	# 右側暗幕與底部漸層
	var night := Color(0.04, 0.09, 0.1)
	draw_polygon(PackedVector2Array([Vector2(700, 0), Vector2(1000, 0), Vector2(1000, 720), Vector2(700, 720)]), PackedColorArray([Color(night, 0), Color(night, 0.9), Color(night, 0.9), Color(night, 0)]))
	draw_rect(Rect2(1000, 0, 280, 720), Color(night, 0.9))
	draw_polygon(PackedVector2Array([Vector2(0, 520), Vector2(1280, 520), Vector2(1280, 720), Vector2(0, 720)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(night, 0.85), Color(night, 0.85)]))
	for e: Array in _dots:
		var y := fposmod(e[0].y - _t * e[2], 720.0)
		var a := 0.2 + 0.2 * sin(_t * 2 + e[3])
		draw_circle(Vector2(e[0].x + sin(_t * 0.6 + e[3]) * 14, y), e[1], Color(1, 0.92, 0.7, a), true, -1, true)
	# 標題
	var f := Art.tile_font()
	var x := 820.0
	draw_style_box(Art.card(Color("0a181bd9"), Color("e8bb79"), 14), Rect2(x + 126, 52, 80, 80))
	draw_string(f, Vector2(x + 126, 112), "雀", HORIZONTAL_ALIGNMENT_CENTER, 80, 54, Art.UI_GOLD)
	draw_string_outline(f, Vector2(x, 222), "夜雀麻將", HORIZONTAL_ALIGNMENT_CENTER, 332, 78, 14, Color(0, 0, 0, 0.5))
	draw_string(f, Vector2(x, 222), "夜雀麻將", HORIZONTAL_ALIGNMENT_CENTER, 332, 78, Color("fff1d4"))
	draw_string(Art.ui_font(), Vector2(x, 266), "頂 樓 泳 池  ·  台 灣 十 六 張", HORIZONTAL_ALIGNMENT_CENTER, 332, 20, Art.UI_DIM)
