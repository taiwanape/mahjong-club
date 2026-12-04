extends Button
## 對局動作按鈕(吃、碰、槓、胡、過):圓角糖果色按鈕,九宮格拉伸以容納較長文字。

const Art := preload("res://scripts/tile_art.gd")
const SKIN := {"吃": "orange", "碰": "blue", "槓": "purple", "過": "green"}

static var _boxes := {}

var label := ""
var tone := Color.WHITE
var _skin: StyleBoxTexture
var _h := 0.0
var _born := 0.0


static func skin(t: String) -> StyleBoxTexture:
	var key: String = SKIN.get(t[0], "red")
	if not _boxes.has(key):
		var tex: Texture2D = load("res://art/home/btn_%s.webp" % key)
		var s := StyleBoxTexture.new()
		s.texture = tex
		var m := tex.get_height() * 0.42
		s.texture_margin_left = m
		s.texture_margin_right = m
		s.texture_margin_top = m
		s.texture_margin_bottom = m
		_boxes[key] = s
	return _boxes[key]


func _init(t: String, c: Color) -> void:
	label = t
	tone = c
	_skin = skin(t)
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(maxf(96, 52 + t.length() * 34), 64)
	for n in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(n, StyleBoxEmpty.new())


func _process(d: float) -> void:
	_h = lerpf(_h, 1.0 if is_hovered() else 0.0, 1 - exp(-d * 14))
	_born = minf(_born + d * 6, 1)
	queue_redraw()


func _draw() -> void:
	var a := _born
	var lift := -3.0 * _h + (2.0 if button_pressed else 0.0)
	var r := Rect2(Vector2(0, lift), size)
	_skin.modulate_color = Color(1, 1, 1, a).lerp(Color(1.12, 1.12, 1.12, a), _h)
	draw_style_box(_skin, r)
	var f := Art.tile_font()
	var fs := 34 if label.length() <= 2 else 26
	var y := size.y / 2 + fs * 0.36 + lift
	draw_string_outline(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 8, Color(tone.darkened(0.7), 0.85 * a))
	draw_string(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(1, 1, 1, a))
