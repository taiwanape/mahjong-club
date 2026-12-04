extends Control
## 主選單封面:會所背景、三位角色同台、視差與光點。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")
const LOGO := preload("res://art/logo.webp")
const BG := preload("res://art/lounge.webp")

var _t := 0.0
var _m := Vector2.ZERO
var _dots := []


func _ready() -> void:
	size = Vector2(1280, 720)
	for i in 60:
		_dots.append([Vector2(randf() * 1280, randf() * 720), randf_range(0.8, 2.6), randf_range(6, 22), randf() * TAU])


func _process(d: float) -> void:
	_t += d
	_m = _m.lerp((get_local_mouse_position() - size / 2).clamp(-size / 2, size / 2) / size, 1 - exp(-d * 4))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(BG, Rect2(Vector2(-30, -20) - _m * 14, Vector2(1340, 760)), false, Color(0.5, 0.46, 0.54))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.01, 0.08, 0.35))
	for e: Array in [[1, Vector2(30, 92), 0.82, 26.0], [3, Vector2(470, 92), 0.82, 26.0], [2, Vector2(235, 36), 1.0, 44.0]]:
		var s: int = e[0]
		var h: float = 720.0 * e[2] + 40
		var p: Vector2 = e[1] - _m * e[3] + Vector2(0, sin(_t * 1.1 + s) * 2)
		Cast.draw_cutout(self, s, Cast.level(s), Rect2(p, Vector2(h / 2, h)), Color.WHITE if s == 2 else Color(0.8, 0.76, 0.84))
	# 右側暗幕與底部漸層
	draw_polygon(PackedVector2Array([Vector2(640, 0), Vector2(1000, 0), Vector2(1000, 720), Vector2(640, 720)]), PackedColorArray([Color(0.04, 0.01, 0.06, 0), Color(0.04, 0.01, 0.06, 0.88), Color(0.04, 0.01, 0.06, 0.88), Color(0.04, 0.01, 0.06, 0)]))
	draw_rect(Rect2(1000, 0, 280, 720), Color(0.04, 0.01, 0.06, 0.88))
	draw_polygon(PackedVector2Array([Vector2(0, 480), Vector2(1280, 480), Vector2(1280, 720), Vector2(0, 720)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.03, 0, 0.05, 0.9), Color(0.03, 0, 0.05, 0.9)]))
	for e: Array in _dots:
		var y := fposmod(e[0].y - _t * e[2], 720.0)
		var a := 0.25 + 0.25 * sin(_t * 2 + e[3])
		draw_circle(Vector2(e[0].x + sin(_t * 0.6 + e[3]) * 14, y), e[1], Color(1, 0.8, 0.45, a), true, -1, true)
	# 標題
	var f := Art.tile_font()
	var x := 820.0
	draw_texture_rect(LOGO, Rect2(988 - 290, 40, 580, 193), false, Color(1, 1, 1, 0.9 + 0.1 * sin(_t * 1.6)))
	draw_string_outline(f, Vector2(x + 27, 195), "夜上海", HORIZONTAL_ALIGNMENT_LEFT, -1, 94, 22, Color(0.9, 0.55, 0.2, 0.14))
	draw_string(f, Vector2(x + 29, 198), "夜上海", HORIZONTAL_ALIGNMENT_LEFT, -1, 94, Color(0.2, 0.05, 0.05))
	draw_string(f, Vector2(x + 27, 195), "夜上海", HORIZONTAL_ALIGNMENT_LEFT, -1, 94, Color("f6d694"))
	draw_string(Art.ui_font(), Vector2(x + 2, 268), "麻 將 會 所", HORIZONTAL_ALIGNMENT_CENTER, 332, 24, Color("e9dcf2"))
