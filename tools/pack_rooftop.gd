extends SceneTree
## 把夜雀(Codex)的換裝圖轉成 art/{id}.webp。用法:godot --headless -s res://tools/pack_rooftop.gd -- <夜雀素材包 wardrobe 資料夾>

func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for id in ["chenglan", "yunfei", "mingzhu"]:
		var img := Image.load_from_file(src.path_join(id + ".png"))
		img.resize(1152, 768, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://art/%s.webp" % id, true, 0.86)
		print(id, " ", img.get_size())
	quit()
