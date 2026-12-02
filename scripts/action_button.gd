extends Button
## 對局動作大字按鈕(吃、碰、槓、胡、過)。

const Art := preload("res://scripts/tile_art.gd")

var label := ""
var tone := Color.WHITE
var _h := 0.0
var _born := 0.0


func _init(t: String, c: Color) -> void:
	label = t
	tone = c
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(maxf(128, 62 + t.length() * 34), 62)
	for n in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(n, StyleBoxEmpty.new())


func _process(d: float) -> void:
	_h = lerpf(_h, 1.0 if is_hovered() else 0.0, 1 - exp(-d * 14))
	_born = minf(_born + d * 6, 1)
	queue_redraw()


func _draw() -> void:
	var g := -3.0 * _h
	var s := size
	var k := 18.0
	var poly := PackedVector2Array([Vector2(k, g), Vector2(s.x, g), Vector2(s.x - k, s.y + g), Vector2(0, s.y + g)])
	var dark := tone.darkened(0.78)
	var mid := tone.darkened(0.45).lerp(tone, 0.35 * _h)
	var a := _born
	draw_colored_polygon(PackedVector2Array([poly[0] + Vector2(3, 7), poly[1] + Vector2(3, 7), poly[2] + Vector2(3, 7), poly[3] + Vector2(3, 7)]), Color(0, 0, 0, 0.45 * a))
	draw_polygon(poly, PackedColorArray([Color(mid, 0.96 * a), Color(dark, 0.9 * a), Color(dark, 0.96 * a), Color(mid, 0.96 * a)]))
	var line := poly.duplicate()
	line.append(poly[0])
	draw_polyline(line, Color(tone.lightened(0.3), a), 2.0, true)
	draw_line(poly[0] + Vector2(6, 3), poly[1] + Vector2(-6, 3), Color(1, 1, 1, 0.25 * a), 1.5, true)
	var f := Art.tile_font()
	var fs := 34
	var y := s.y / 2 + 12 + g
	draw_string_outline(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, s.x, fs, 10, Color(dark.darkened(0.4), a))
	draw_string(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, s.x, fs, Color(tone.lightened(0.72), a))
