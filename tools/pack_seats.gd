extends SceneTree
## Codex 坐姿立繪(洋紅底)→ 去背、去洋紅溢色 → art/rooftop/{id}_seat_{lv}.webp
## godot --headless --path . -s res://tools/pack_seats.gd -- <來源資料夾>


func _key(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			# 洋紅程度:紅藍高、綠低
			var m := minf(c.r, c.b) - c.g
			var a := clampf(1.0 - (m - 0.22) / 0.3, 0.0, 1.0)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# 邊緣去溢色:把多出來的紅藍壓回綠的程度
			if m > 0.0:
				var lim := c.g + maxf(0.0, m * 0.25)
				c.r = minf(c.r, maxf(lim, c.r - m * (1.0 - a)))
				c.b = minf(c.b, lim)
			c.a = a
			img.set_pixel(x, y, c)


func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for id in ["mingzhu", "yunfei", "chenglan"]:
		for lv in 2:
			var p := "%s/rf_%s/%s_seat_%d.png" % [src, id, id, lv]
			if not FileAccess.file_exists(p):
				print("skip ", p)
				continue
			var img := Image.load_from_file(p)
			img.convert(Image.FORMAT_RGBA8)
			img.resize(768, 576, Image.INTERPOLATE_LANCZOS)
			_key(img)
			var out := "res://art/rooftop/%s_seat_%d.webp" % [id, lv]
			img.save_webp(out, true, 0.88)
			print("ok ", out)
	quit()
