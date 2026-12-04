extends Control
## 主選單封面:頂樓泳池實景、三位角色坐在桌邊、輕微視差與水面光點。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")
const BG := preload("res://art/rooftop/terrace.webp")
const Table := preload("res://scripts/table.gd")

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
	draw_texture_rect(BG, Rect2(Vector2(-24, -14) - _m * 18, Vector2(1328, 748)), false, Color(0.82, 0.78, 0.74))
	# 三位角色坐在桌邊,位置與牌桌相同;對家下半身藏在桌後
	for s in [2, 3, 1]:
		var b: Rect2 = Table.BOXES[s]
		var box := Rect2(b.position * Vector2(1280, 720), b.size * Vector2(1280, 720))
		var r := Rect2(box.position - _m * 18 + Vector2(0, sin(_t * 1.1 + s) * 2), box.size)
		var o := Cast.cutout(s, 0)
		var src: Rect2 = o[1]
		var cut := 1.0 if s != 2 else clampf((0.516 * 720 - r.position.y) / r.size.y, 0, 1)
		draw_texture_rect_region(o[0], Rect2(r.position, Vector2(r.size.x, r.size.y * cut)), Rect2(src.position, Vector2(src.size.x, src.size.y * cut)))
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
