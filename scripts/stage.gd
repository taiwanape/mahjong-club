extends Control
## 單張全身立繪卡(選角與圖鑑用)。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")

var id := ""
var caption := ""
var badge := ""      # 右上角標記(選角時顯示座位)
var picked := false
var dim := false     # 選角時未選的卡變暗


func _init(who: String, px: Vector2) -> void:
	id = who
	custom_minimum_size = px
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, custom_minimum_size)
	draw_style_box(Art.box(Color("e2b660") if picked else Color("8e7853"), 8), r.grow(3 if picked else 2))
	draw_rect(r, Color("2a1a14"))
	Cast.draw_stand(self, id, Rect2(r.position + Vector2(4, 6), r.size - Vector2(8, 6)), Color(0.62, 0.6, 0.58) if dim else Color.WHITE)
	if caption != "":
		draw_rect(Rect2(0, r.size.y - 52, r.size.x, 52), Color("1a0f0cd8"))
		draw_string(Art.tile_font(), Vector2(0, r.size.y - 26), Cast.INFO[id].name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Art.UI_GOLD)
		draw_string(Art.ui_font(), Vector2(0, r.size.y - 8), caption, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color("fff1d4"))
	if badge != "":
		var b := Rect2(r.size.x - 58, 8, 50, 30)
		draw_style_box(Art.box(Color("b3262c"), 6), b)
		draw_string(Art.ui_font(), b.position + Vector2(0, 21), badge, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 16, Color.WHITE)
