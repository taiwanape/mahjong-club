extends Control
## 胡牌特寫:斜帶、角色立繪、大字與金色火花。播完自動移除。

const Cast := preload("res://scripts/cast.gd")
const Art := preload("res://scripts/tile_art.gd")

var seat := 0
var text := ""
var duration := 1.8
var _t := 0.0
var _sparks := []


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var video := Cast.win_video(seat)
	if video:
		duration = 8.0
		var vp := VideoStreamPlayer.new()
		vp.stream = video
		vp.expand = true
		vp.position = Vector2(150, 60)
		vp.size = Vector2(400, 600)
		vp.finished.connect(queue_free)
		add_child(vp)
		vp.play()
	for i in 90:
		_sparks.append([Vector2.from_angle(randf() * TAU) * randf_range(120, 720), randf_range(1.5, 5.0), randf_range(0, 0.35)])


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var p := _t / duration
	var enter := 1.0 - pow(1.0 - clampf(p / 0.16, 0, 1), 3)
	var fade := 1.0 - clampf((p - 0.86) / 0.14, 0, 1)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.55 * enter * fade))
	var h := 130.0 * enter * fade
	var slant := 40.0
	var band := func(half: float, c: Color) -> void:
		if half > 1:
			draw_colored_polygon(PackedVector2Array([Vector2(0, 360 - half + slant), Vector2(1280, 360 - half - slant), Vector2(1280, 360 + half - slant), Vector2(0, 360 + half + slant)]), c)
	band.call(h + 8, Color("e0b454"))
	band.call(h, Color("7d1512"))
	# 放射光
	var c := Vector2(880, 360)
	for i in 16:
		var a := i * TAU / 16 + _t * 0.5
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 260, c + Vector2.from_angle(a + 0.16) * 260]), Color(1, 0.8, 0.35, 0.10 * fade * enter))
	# 立繪
	var s := 330.0
	var sh := 330.0 if seat == 0 else 560.0
	var sy := 360 - sh / 2
	var x := lerpf(-400, 150, enter) + p * 24
	draw_style_box(Art.box(Color("e0b454", fade), 22), Rect2(x - 6, sy - 6, s + 12, sh + 12))
	if seat == 0:
		Art.portrait(self, seat, Rect2(x, sy, s, sh), Color(1, 1, 1, fade))
	else:
		Cast.draw_outfit(self, seat, Cast.level(seat), Rect2(x, sy, s, sh), Color(1, 1, 1, fade))
	# 大字
	var pop := 1.0 + 0.8 * (1.0 - clampf((p - 0.1) / 0.12, 0, 1))
	var fs := int(170 * pop)
	var f := Art.tile_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var alpha := clampf((p - 0.08) / 0.1, 0, 1) * fade
	var pos := Vector2(880 - w / 2, 360 + fs * 0.36)
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(0.25, 0.02, 0.02, alpha))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.86, 0.45, alpha))
	for e: Array in _sparks:
		var q := clampf((p - 0.12 - e[2] * 0.3) / 0.75, 0, 1)
		if q > 0:
			var at: Vector2 = c + e[0] * (1.0 - pow(1.0 - q, 2)) + Vector2(0, 160 * q * q)
			draw_circle(at, e[1] * (1 - q), Color(1, 0.8, 0.3, (1 - q) * fade), true, -1, true)
