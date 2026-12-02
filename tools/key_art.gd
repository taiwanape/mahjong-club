extends SceneTree
## 純色去背並轉 WebP。godot --headless --path . -s res://tools/key_art.gd -- 來源資料夾


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for e: Array in [["manli", 0], ["ruolan", 1], ["weian", 0]]:
		var img := Image.load_from_file(dir.path_join(e[0] + "_cut.png"))
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				# key 通道超出其他通道的量即為背景量
				var k: float = c.g - maxf(c.r, c.b) if e[1] == 0 else minf(c.r, c.b) - c.g
				var a := 1.0 - smoothstep(0.08, 0.3, k)
				if k > 0:
					var lim: float = k * (0.95 if a < 0.98 or k > 0.1 else 0.0)
					if e[1] == 0:
						c.g -= lim
					else:
						c.r -= lim
						c.b -= lim
				c.a = a
				img.set_pixel(x, y, c)
		img.fix_alpha_edges()
		img.save_webp("res://art/%s_cut.webp" % e[0], true, 0.9)
	var felt := Image.load_from_file(dir.path_join("felt.png"))
	felt.convert(Image.FORMAT_RGB8)
	felt.save_webp("res://art/felt.webp", true, 0.9)
	quit()
