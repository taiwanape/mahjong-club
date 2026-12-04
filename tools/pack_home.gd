extends SceneTree
## Codex 午後客廳素材(洋紅底)→ 去背、去洋紅溢色、縮圖 → art/home/*.webp
## godot --headless --path . -s res://tools/pack_home.gd -- <來源資料夾 art4>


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
			if m > 0.0:
				var lim := c.g + maxf(0.0, m * 0.25)
				c.r = minf(c.r, maxf(lim, c.r - m * (1.0 - a)))
				c.b = minf(c.b, lim)
			c.a = a
			img.set_pixel(x, y, c)


func _pack(src: String, out: String, scale: float, key := true) -> void:
	if not FileAccess.file_exists(src):
		print("skip ", src)
		return
	var img := Image.load_from_file(src)
	img.convert(Image.FORMAT_RGBA8)
	img.resize(roundi(img.get_width() * scale), roundi(img.get_height() * scale), Image.INTERPOLATE_LANCZOS)
	if key:
		_key(img)
	img.save_webp("res://art/home/" + out, true, 0.88)
	print("ok ", out, " ", img.get_size())


func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for id in ["xiaoqing", "yating", "yijun"]:
		for lv in 2:
			_pack("%s/%s/%s_seat_%d.png" % [src, id, id, lv], "%s_seat_%d.webp" % [id, lv], 0.6)
		_pack("%s/%s/%s_poster.png" % [src, id, id], "%s_poster.webp" % id, 0.6)
	_pack(src + "/room/room.png", "room.webp", 1.0, false)
	for b in ["orange", "blue", "purple", "red", "green"]:
		_pack("%s/ui/btn_%s.png" % [src, b], "btn_%s.webp" % b, 0.5)
	quit()
