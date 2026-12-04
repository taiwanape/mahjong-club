extends StyleBox
## 美術九宮格樣式:k 為 0 時依高度等比縮放(按鈕、名牌用三段式)。

var tex: Texture2D
var cap := Vector2.ZERO
var k := 0.0
var mod := Color.WHITE


static func make(t: Texture2D, cap_: Vector2, k_ := 0.0, margin := 0.0, mod_ := Color.WHITE) -> StyleBox:
	var b: StyleBox = load("res://scripts/tex_box.gd").new()
	b.tex = t
	b.cap = cap_
	b.k = k_
	b.mod = mod_
	b.set_content_margin_all(margin)
	return b


func _draw(ci: RID, rect: Rect2) -> void:
	var t := tex.get_size()
	var s := k if k > 0 else rect.size.y / t.y
	var c := (cap * s).min(rect.size / 2)
	var dx := [0.0, c.x, rect.size.x - c.x, rect.size.x]
	var dy := [0.0, c.y, rect.size.y - c.y, rect.size.y]
	var sx := [0.0, cap.x, t.x - cap.x, t.x]
	var sy := [0.0, cap.y, t.y - cap.y, t.y]
	for i in 3:
		for j in 3:
			var d := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if d.size.x > 0 and d.size.y > 0:
				d.position += rect.position
				RenderingServer.canvas_item_add_texture_rect_region(ci, d, tex.get_rid(), Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j]), mod)
