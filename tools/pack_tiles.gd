extends SceneTree
## 牌面零件:白底轉透明、裁切、拼成 6x3(每格 192)。godot --headless --path . -s res://tools/pack_tiles.gd -- 來源資料夾

const C := 192


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var sheet := Image.create_empty(C * 6, C * 3, false, Image.FORMAT_RGBA8)
	var n := 0
	for e: Array in [["parts", 3, 2], ["sticks", 3, 1], ["flowers", 4, 2]]:
		var img := Image.load_from_file(dir.path_join(e[0] + ".png"))
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width() / e[1]
		var h: int = img.get_height() / e[2]
		for i in e[1] * e[2]:
			var cell := img.get_region(Rect2i(i % e[1] * w, i / e[1] * h, w, h))
			_clear(cell)
			cell = cell.get_region(cell.get_used_rect())
			var k := float(C - 8) / maxi(cell.get_width(), cell.get_height())
			cell.resize(roundi(cell.get_width() * k), roundi(cell.get_height() * k), Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), Vector2i(n % 6, n / 6) * C + (Vector2i.ONE * C - cell.get_size()) / 2)
			print(n, " ", cell.get_size())
			n += 1
	sheet.fix_alpha_edges()
	sheet.save_webp("res://art/tiles.webp", true, 0.93)
	quit()


func _clear(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var a := 1.0 - minf(c.r, minf(c.g, c.b))
			if a < 0.03:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			# 近白才透明,其餘保持實色;再略提亮
			var k := smoothstep(0.03, 0.22, a)
			for ch in 3:
				c[ch] = pow(clampf((c[ch] - (1.0 - k)) / k, 0, 1), 0.86)
			c.a = k
			img.set_pixel(x, y, c)
