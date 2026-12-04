extends Control
## 胡牌特寫:去背立繪滑入、光束、大字與金色火花。播完自動移除。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")

const BURST := preload("res://art/burst.webp")

var seat := 0
var text := ""
var duration := 2.0
var _t := 0.0
var _sparks := []
var _streaks := []


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var video := Cast.win_video(seat)
	if video:
		duration = 8.0
		var vp := VideoStreamPlayer.new()
		vp.stream = video
		vp.expand = true
		vp.position = Vector2(110, 40)
		vp.size = Vector2(430, 640)
		vp.finished.connect(queue_free)
		add_child(vp)
		vp.play()
	for i in 130:
		_sparks.append([Vector2.from_angle(randf() * TAU) * randf_range(100, 760), randf_range(1.0, 4.0), randf_range(0, 0.35)])
	for i in 26:
		_streaks.append([randf_range(120, 600), randf_range(200, 700), randf_range(1200, 3200), randf_range(1, 5), randf() * 1400])


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var p := _t / duration
	var enter := 1.0 - pow(1.0 - clampf(_t / 0.35, 0, 1), 4)
	var fade := 1.0 - clampf((p - 0.86) / 0.14, 0, 1)
	var a := enter * fade
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0, 0.04, 0.72 * a))
	# 中央光帶:上下漸淡
	var core := Color(0.55, 0.06, 0.16, 0.95 * a)
	var none := Color(0.2, 0.02, 0.12, 0.0)
	var y0 := 400.0
	var y1 := 320.0
	var h := 190.0 * enter
	draw_polygon(PackedVector2Array([Vector2(0, y0 - h), Vector2(1280, y1 - h), Vector2(1280, y1), Vector2(0, y0)]), PackedColorArray([none, none, core, core]))
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(1280, y1), Vector2(1280, y1 + h), Vector2(0, y0 + h)]), PackedColorArray([core, core, none, none]))
	for s: Array in _streaks:
		var x := fposmod(s[4] - _t * s[2], 2200.0) - 500
		draw_line(Vector2(x, s[0]), Vector2(x + s[1], s[0] - s[1] / 16), Color(1, 0.75, 0.45, 0.16 * a), s[3], true)
	var c := Vector2(900, 350)
	for e: Array in [[0.12, 980.0, 0.85], [-0.07, 1250.0, 0.45]]:
		var z: float = e[1] * (0.6 + 0.4 * enter)
		draw_set_transform(c, _t * e[0])
		draw_texture_rect(BURST, Rect2(-z / 2, -z / 2, z, z), false, Color(1, 1, 1, e[2] * a))
	draw_set_transform(Vector2.ZERO)
	# 立繪
	var sx := lerpf(-520, 20, enter) + p * 26
	if seat == 0:
		var r := Rect2(sx + 100, 190, 340, 340)
		draw_style_box(Art.box(Color(1, 0.8, 0.45, a), 6), r.grow(3))
		Art.portrait(self, seat, r, Color(1, 1, 1, a))
	else:
		var hh := 1080.0
		Cast.draw_cutout(self, seat, Cast.level(seat), Rect2(sx - 66, 252, hh * 0.72, 0), Color(0, 0, 0, 0.45 * a))
		Cast.draw_cutout(self, seat, Cast.level(seat), Rect2(sx - 80, 240, hh * 0.72, 0), Color(1, 1, 1, a))
	# 大字
	var q := clampf((_t - 0.18) / 0.2, 0, 1)
	var pop := 1.0 + 1.4 * pow(1.0 - q, 3)
	var fs := 190
	var f := Art.tile_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ta := q * fade
	draw_set_transform(c, -0.06, Vector2(pop, pop))
	var pos := Vector2(-w / 2, fs * 0.36)
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 48, Color(1, 0.55, 0.15, 0.16 * ta))
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(0.24, 0.02, 0.05, ta))
	draw_string(f, pos + Vector2(0, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.75, 0.42, 0.12, ta))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.9, 0.62, ta))
	draw_set_transform(Vector2.ZERO)
	# 衝擊波與火花
	var k := clampf((_t - 0.3) / 0.6, 0, 1)
	if k > 0 and k < 1:
		draw_arc(c, 90 + k * 620, 0, TAU, 96, Color(1, 0.85, 0.5, (1 - k) * 0.6), 10 * (1 - k) + 1, true)
	for e: Array in _sparks:
		var z := clampf((p - 0.14 - e[2] * 0.3) / 0.72, 0, 1)
		if z > 0:
			var at: Vector2 = c + e[0] * (1.0 - pow(1.0 - z, 3)) + Vector2(0, 170 * z * z)
			draw_circle(at, e[1] * (1 - z), Color(1, 0.82, 0.4, (1 - z) * fade), true, -1, true)
