extends SceneTree
## 寫實版美術:洋紅去背、拼圖集、換裝圖合成會所背景。
## godot --headless --path . -s res://tools/pack_photo.gd -- 素材根目錄(內含 ph_manli/ ph_ruolan/ ph_weian/ ph_scene/)

const IDS := ["manli", "ruolan", "weian"]


func _init() -> void:
	var root: String = OS.get_cmdline_user_args()[0]
	var lounge := Image.load_from_file(root.path_join("ph_scene/lounge.png"))
	lounge.convert(Image.FORMAT_RGB8)
	var bg := lounge.duplicate()
	bg.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	bg.save_webp("res://art/lounge.webp", true, 0.88)
	for id: String in IDS:
		var d := root.path_join("ph_" + id)
		# 坐姿 3 張 → 3 欄
		var seat := Image.create_empty(768 * 3, 576, false, Image.FORMAT_RGBA8)
		for lv in 3:
			var img := _key(Image.load_from_file(d.path_join("%s_seat_%d.png" % [id, lv])))
			img.resize(768, 576, Image.INTERPOLATE_LANCZOS)
			seat.blit_rect(img, Rect2i(0, 0, 768, 576), Vector2i(768 * lv, 0))
		seat.save_webp("res://art/%s_seat.webp" % id, true, 0.9)
		# 全身:去背版(封面、特寫)與合成背景版(圖鑑)
		var full := _key(Image.load_from_file(d.path_join(id + "_full.png")))
		full.resize(1536, 1024, Image.INTERPOLATE_LANCZOS)
		full.save_webp("res://art/%s_cut.webp" % id, true, 0.9)
		var sheet := Image.create_empty(1536, 1024, false, Image.FORMAT_RGBA8)
		for c in 3:
			var piece := lounge.get_region(Rect2i(300 + c * 420, 60, 512, 1020))
			piece.convert(Image.FORMAT_RGBA8)
			piece.resize(512, 1024, Image.INTERPOLATE_LANCZOS)
			for y in piece.get_height():
				for x in piece.get_width():
					piece.set_pixel(x, y, piece.get_pixel(x, y).darkened(0.35))
			sheet.blit_rect(piece, Rect2i(0, 0, 512, 1024), Vector2i(512 * c, 0))
		sheet.blend_rect(full, Rect2i(0, 0, 1536, 1024), Vector2i.ZERO)
		sheet.convert(Image.FORMAT_RGB8)
		sheet.save_webp("res://art/%s.webp" % id, true, 0.88)
		var face := Image.load_from_file(d.path_join(id + "_face.png"))
		face.convert(Image.FORMAT_RGB8)
		face.resize(1152, 384, Image.INTERPOLATE_LANCZOS)
		face.save_webp("res://art/%s_face.webp" % id, true, 0.88)
		print(id, " ok")
	var btn := _key(Image.load_from_file(root.path_join("ph_scene/act_buttons.png")))
	btn.resize(768, 256, Image.INTERPOLATE_LANCZOS)
	btn.save_webp("res://art/act_buttons.webp", true, 0.9)
	quit()


## 洋紅背景轉透明並去除溢色。
func _key(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var k := minf(c.r, c.b) - c.g
			var a := 1.0 - smoothstep(0.1, 0.32, k)
			if k > 0:
				var lim := k * (0.95 if a < 0.98 or k > 0.1 else 0.0)
				c.r -= lim
				c.b -= lim
			c.a = a
			img.set_pixel(x, y, c)
	img.fix_alpha_edges()
	return img
