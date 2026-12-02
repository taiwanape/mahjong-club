extends SceneTree
## 原圖轉 WebP。godot --headless --path . -s res://tools/pack_art.gd -- 來源資料夾


func _init() -> void:
	for n: String in ["club", "manli", "ruolan", "weian"]:
		var img := Image.load_from_file(OS.get_cmdline_user_args()[0].path_join(n + ".png"))
		img.convert(Image.FORMAT_RGB8)
		img.save_webp("res://art/%s.webp" % n, true, 0.88)
	quit()
