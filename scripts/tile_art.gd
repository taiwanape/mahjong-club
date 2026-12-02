extends RefCounted
## 以程式繪製的麻將牌。牌面座標系為 60x84(含下緣厚度),由 Transform2D 縮放/旋轉。

const Rules := preload("res://scripts/rules.gd")
const W := 60.0
const H := 84.0

const RED := Color("b8231f")
const GREEN := Color("146b3f")
const BLUE := Color("1c3f8f")
const INK := Color("1d1d22")

const Cast := preload("res://scripts/cast.gd")

static var _xf := Transform2D.IDENTITY
static var _tile_font: Font
static var _ui_font: Font
static var _boxes := {}


static func tile_font() -> Font:
	if _tile_font == null:
		_tile_font = _load_font("res://fonts/NotoSerifTC-subset.ttf", 700)
	return _tile_font


static func ui_font() -> Font:
	if _ui_font == null:
		_ui_font = _load_font("res://fonts/NotoSansTC-subset.ttf", 500)
	return _ui_font


static func _load_font(path: String, weight: int) -> Font:
	var file: FontFile = load(path)
	file.generate_mipmaps = true
	var f := FontVariation.new()
	f.base_font = file
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


static func box(color: Color, radius := 7, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var key := [color, radius, border, bw]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = color
		s.set_corner_radius_all(radius)
		s.border_color = border
		s.set_border_width_all(bw)
		_boxes[key] = s
	return _boxes[key]


## 角色頭像(0 為玩家)。
static func portrait(ci: CanvasItem, seat: int, rect: Rect2, mod := Color.WHITE) -> void:
	Cast.draw_face(ci, seat, rect, mod)


## kind < 0 畫牌背。mark: 0 一般、1 高亮、2 變暗
static func draw(ci: CanvasItem, xf: Transform2D, kind: int, mark := 0) -> void:
	_xf = xf
	ci.draw_set_transform_matrix(xf)
	ci.draw_style_box(box(Color(0, 0, 0, 0.16), 12), Rect2(-1, 5, W + 6, H + 3))
	ci.draw_style_box(box(Color(0, 0, 0, 0.3), 9), Rect2(1, 4, W + 2, H))
	ci.draw_style_box(box(Color("0f4a31")), Rect2(0, 10, W, H - 10))
	ci.draw_style_box(box(Color("1f7a50")), Rect2(0, 8, W, H - 11))
	ci.draw_style_box(box(Color("b9a877")), Rect2(0, 4, W, H - 9))
	ci.draw_style_box(box(Color("e6dab6")), Rect2(0, 3, W, H - 10))
	if kind < 0:
		ci.draw_style_box(box(Color("17764b"), 7, Color("0e5535"), 1), Rect2(0, 0, W, H - 8))
		ci.draw_style_box(box(Color("2fa06b"), 6), Rect2(2, 2, W - 4, 30))
		ci.draw_style_box(box(Color("23885a"), 6), Rect2(2, 10, W - 4, H - 22))
		var m := Vector2(W / 2, (H - 8) / 2)
		ci.draw_polyline(PackedVector2Array([m + Vector2(0, -20), m + Vector2(15, 0), m + Vector2(0, 20), m + Vector2(-15, 0), m + Vector2(0, -20)]), Color(0.75, 0.95, 0.7, 0.35), 2.0, true)
		ci.draw_circle(m, 5, Color(0.75, 0.95, 0.7, 0.3), true, -1, true)
	else:
		var border := Color("f5a623") if mark == 1 else Color("cdbf95")
		ci.draw_style_box(box(Color("f6efd9"), 7, border, 4 if mark == 1 else 1), Rect2(0, 0, W, H - 8))
		ci.draw_style_box(box(Color("fffcf2"), 6), Rect2(3, 3, W - 6, 46))
		ci.draw_style_box(box(Color("fbf6e6"), 5), Rect2(3, 24, W - 6, H - 35))
		_face(ci, kind)
		ci.draw_style_box(box(Color(1, 1, 1, 0.5), 3), Rect2(6, 2, W - 12, 2))
		if mark == 2:
			ci.draw_style_box(box(Color(0.1, 0.15, 0.12, 0.45)), Rect2(0, 0, W, H - 8))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## 只畫牌面(供 3D 圖集)。
static func face_only(ci: CanvasItem, xf: Transform2D, kind: int) -> void:
	_xf = xf
	ci.draw_set_transform_matrix(xf)
	_face(ci, kind)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func glass(on := false) -> StyleBoxFlat:
	var key := ["glass", on]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.07, 0.05, 0.11, 0.82)
		s.set_corner_radius_all(10)
		s.border_color = Color(1, 0.78, 0.4, 0.75) if on else Color(1, 1, 1, 0.14)
		s.set_border_width_all(1)
		s.shadow_color = Color(1, 0.7, 0.25, 0.22) if on else Color(0, 0, 0, 0.4)
		s.shadow_size = 12 if on else 8
		_boxes[key] = s
	return _boxes[key]


static func _text(ci: CanvasItem, s: String, y: float, size: int, color: Color, x := 0.0, w := W) -> void:
	# 以四倍字級繪製再縮小,放大時仍銳利
	ci.draw_set_transform_matrix(_xf * Transform2D(0, Vector2(0.25, 0.25), 0, Vector2.ZERO))
	ci.draw_string(tile_font(), Vector2(x, y) * 4, s, HORIZONTAL_ALIGNMENT_CENTER, w * 4, size * 4, color)
	ci.draw_set_transform_matrix(_xf)


static func _face(ci: CanvasItem, kind: int) -> void:
	if kind < 9:
		_text(ci, Rules.NUM[kind], 35, 34, INK)
		_text(ci, "萬", 69, 34, RED)
	elif kind < 18:
		_pin(ci, kind - 8)
	elif kind < 27:
		_sou(ci, kind - 17)
	elif kind == 33:
		ci.draw_rect(Rect2(11, 12, 38, 52), BLUE, false, 4)
		ci.draw_rect(Rect2(17, 18, 26, 40), BLUE, false, 1.5)
	elif kind < 34:
		var color: Color = RED if kind == 31 else (GREEN if kind == 32 else INK)
		_text(ci, Rules.HONORS[kind - 27], 56, 50, color)
	else:
		var i := kind - 34
		var petal: Color = [Color("e06a9a"), Color("d8453a"), Color("e0a020"), Color("5a86d0")][i % 4]
		var c := Vector2(40, 54)
		for n in 5:
			ci.draw_circle(c + Vector2.from_angle(n * TAU / 5 - PI / 2) * 8, 6, petal, true, -1, true)
		ci.draw_circle(c, 4, Color("fff2b0"), true, -1, true)
		ci.draw_line(Vector2(12, 68), Vector2(32, 58), GREEN, 3, true)
		_text(ci, Rules.FLOWERS[i], 36, 34, RED if i < 4 else GREEN)
		_text(ci, str(i % 4 + 1), 17, 15, BLUE, 42, 14)


static func _dot(ci: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(p, r, color, true, -1, true)
	ci.draw_circle(p, r * 0.68, Color("fcf8ea"), true, -1, true)
	ci.draw_circle(p, r * 0.46, color, true, -1, true)


static func _pin(ci: CanvasItem, n: int) -> void:
	var l := 17.0
	var r := 43.0
	match n:
		1:
			var c := Vector2(30, 38)
			ci.draw_circle(c, 23, GREEN, true, -1, true)
			ci.draw_circle(c, 19, Color("fcf8ea"), true, -1, true)
			for i in 10:
				ci.draw_circle(c + Vector2.from_angle(i * TAU / 10) * 14, 3.6, GREEN, true, -1, true)
			ci.draw_circle(c, 8, RED, true, -1, true)
			ci.draw_circle(c, 3, Color("fcf8ea"), true, -1, true)
		2:
			_dot(ci, Vector2(30, 21), 12, GREEN)
			_dot(ci, Vector2(30, 55), 12, BLUE)
		3:
			_dot(ci, Vector2(15, 17), 9.5, BLUE)
			_dot(ci, Vector2(30, 38), 9.5, RED)
			_dot(ci, Vector2(45, 59), 9.5, GREEN)
		4:
			for i in 4:
				_dot(ci, Vector2(l if i % 2 == 0 else r, 22 if i < 2 else 54), 10.5, BLUE if i in [0, 3] else GREEN)
		5:
			for i in 4:
				_dot(ci, Vector2(15 if i % 2 == 0 else 45, 17 if i < 2 else 59), 9.5, BLUE if i in [0, 3] else GREEN)
			_dot(ci, Vector2(30, 38), 9.5, RED)
		6:
			for i in 6:
				_dot(ci, Vector2(l if i % 2 == 0 else r, [15, 39, 61][i / 2]), 9.5, GREEN if i < 2 else RED)
		7:
			for i in 3:
				_dot(ci, Vector2(14 + i * 16, 12 + i * 8), 7, GREEN)
			for i in 4:
				_dot(ci, Vector2(l + 1 if i % 2 == 0 else r - 1, 46 if i < 2 else 63), 7.5, RED)
		8:
			for i in 8:
				_dot(ci, Vector2(19 if i % 2 == 0 else 41, 13 + (i / 2) * 16.7), 7.6, BLUE)
		9:
			for i in 9:
				_dot(ci, Vector2(13 + (i % 3) * 17, 15 + (i / 3) * 23), 7.8, [GREEN, RED, BLUE][i / 3])


static func _stick(ci: CanvasItem, x: float, y: float, h: float, color: Color, tilt := 0.0) -> void:
	var d := Vector2(tilt, h / 2)
	var c := Vector2(x, y)
	ci.draw_line(c - d, c + d, color, 6, true)
	for k: float in [-1.0, 0.0, 1.0]:
		ci.draw_circle(c + d * k, 4.2, color, true, -1, true)
	ci.draw_line(c - d * 0.75, c - d * 0.25, Color("fcf8ea"), 1.6, true)
	ci.draw_line(c + d * 0.25, c + d * 0.75, Color("fcf8ea"), 1.6, true)


static func _sou(ci: CanvasItem, n: int) -> void:
	match n:
		1:
			# 么雞
			for i in 5:
				var a := -0.5 + i * 0.33
				var tip := Vector2(24, 44) + Vector2.from_angle(PI / 2 + a) * 26
				ci.draw_line(Vector2(26, 42), tip, GREEN, 4, true)
				ci.draw_circle(tip, 4, BLUE if i % 2 == 0 else RED, true, -1, true)
			ci.draw_circle(Vector2(30, 37), 13, GREEN, true, -1, true)
			ci.draw_circle(Vector2(27, 39), 7.5, RED, true, -1, true)
			ci.draw_line(Vector2(36, 30), Vector2(40, 18), GREEN, 8, true)
			ci.draw_circle(Vector2(40, 16), 7.5, GREEN, true, -1, true)
			ci.draw_circle(Vector2(42, 15), 2.4, Color.WHITE, true, -1, true)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(47, 13), Vector2(55, 17), Vector2(46, 20)]), Color("e0a020"))
			ci.draw_line(Vector2(38, 9), Vector2(35, 4), RED, 3, true)
			ci.draw_line(Vector2(41, 9), Vector2(41, 3), RED, 3, true)
		2:
			_stick(ci, 30, 22, 22, GREEN)
			_stick(ci, 30, 56, 22, BLUE)
		3:
			_stick(ci, 30, 21, 22, RED)
			_stick(ci, 18, 56, 22, BLUE)
			_stick(ci, 42, 56, 22, GREEN)
		4:
			for i in 4:
				_stick(ci, 18 if i % 2 == 0 else 42, 21 if i < 2 else 56, 22, GREEN if i in [0, 3] else BLUE)
		5:
			for i in 4:
				_stick(ci, 14 if i % 2 == 0 else 46, 21 if i < 2 else 56, 22, GREEN if i in [0, 3] else BLUE)
			_stick(ci, 30, 38, 22, RED)
		6:
			for i in 6:
				_stick(ci, 14 + (i % 3) * 16, 21 if i < 3 else 56, 22, GREEN if i < 3 else BLUE)
		7:
			_stick(ci, 30, 13, 13, RED)
			for i in 6:
				_stick(ci, 14 + (i % 3) * 16, 37 if i < 3 else 61, 14, GREEN if i % 3 != 1 else BLUE)
		8:
			for i in 2:
				var y := 22.0 if i == 0 else 55.0
				var f := 1.0 if i == 0 else -1.0
				_stick(ci, 11, y, 22, GREEN if i == 0 else BLUE)
				_stick(ci, 49, y, 22, GREEN if i == 0 else BLUE)
				_stick(ci, 24, y, 20, GREEN if i == 0 else BLUE, -4 * f)
				_stick(ci, 36, y, 20, GREEN if i == 0 else BLUE, 4 * f)
		9:
			for i in 9:
				_stick(ci, 13 + (i % 3) * 17, 14 + (i / 3) * 24, 14, [GREEN, RED, BLUE][i % 3])
