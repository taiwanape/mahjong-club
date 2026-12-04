extends Control
## 單張造型立繪(解鎖畫面與圖鑑用)。未解鎖顯示暗影。

const Art := preload("res://scripts/tile_art.gd")
const Cast := preload("res://scripts/cast.gd")

var seat := 1
var lv := 0
var locked := false
var caption := ""


func _init(s: int, level: int, px: Vector2) -> void:
	seat = s
	lv = level
	custom_minimum_size = px
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, custom_minimum_size)
	draw_style_box(Art.box(Color("8e7853"), 6), r.grow(2))
	if locked:
		draw_rect(r, Color("6b2228"))
		# 未解鎖:只露剪影
		var o := Cast.cutout(seat, lv)
		var src: Rect2 = o[1]
		src.size.y = src.size.x * r.size.y / r.size.x
		draw_texture_rect_region(o[0], r, src, Color("06100f"))
		draw_string(Art.tile_font(), Vector2(0, r.size.y * 0.62), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 56, Color("e8bb79", 0.8))
	else:
		Cast.draw_outfit(self, seat, lv, r)
	if caption != "":
		draw_rect(Rect2(0, r.size.y - 34, r.size.x, 34), Color("3a1216d0"))
		draw_string(Art.ui_font(), Vector2(0, r.size.y - 11), caption, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Color("fff1d4"))
