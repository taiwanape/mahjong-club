extends SceneTree
## 介面、背景與表情美術轉 WebP。godot --headless --path . -s res://tools/pack_ui.gd -- ui資料夾 bg資料夾 face資料夾

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for e: Array in [[0, "panel", 1024, 1024, 0], [0, "btn_red", 768, 192, 0], [0, "btn_dark", 768, 192, 0], [0, "plate", 768, 240, 0], [0, "burst", 768, 768, 1], [0, "logo", 1152, 384, 1], [1, "lounge", 1536, 1024, 0], [1, "felt", 1024, 1024, 0], [1, "back", 384, 512, 0], [1, "wood", 1024, 256, 0], [2, "manli_face", 1152, 384, 0], [2, "ruolan_face", 1152, 384, 0], [2, "weian_face", 1152, 384, 0]]:
		var img := Image.load_from_file(a[e[0]].path_join(e[1] + ".png"))
		img.convert(Image.FORMAT_RGBA8)
		print(e[1], " ", img.get_size())
		if img.get_size() != Vector2i(e[2], e[3]):
			img.resize(e[2], e[3], Image.INTERPOLATE_LANCZOS)
		if e[4] == 1:
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					var m := clampf((maxf(c.r, maxf(c.g, c.b)) - 0.03) / 0.97, 0, 1)
					img.set_pixel(x, y, Color(c.r / maxf(m, 0.01), c.g / maxf(m, 0.01), c.b / maxf(m, 0.01), m).clamp())
		else:
			img.convert(Image.FORMAT_RGB8)
		img.save_webp("res://art/%s.webp" % e[1], true, 0.88)
	quit()
