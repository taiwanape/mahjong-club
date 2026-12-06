extends SceneTree
## Codex 台灣老厝素材(洋紅底)→ 去背、去洋紅溢色、縮圖 → art/tw/*.webp
## godot --headless --path . -s res://tools/pack_tw.gd -- <來源資料夾 tw>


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
	img.save_webp("res://art/tw/" + out, true, 0.88)
	print("ok ", out, " ", img.get_size())


func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for id in ["aling", "xiaoqing", "axue", "alan", "abo"]:
		for kind in ["stand", "lean", "front"]:
			_pack("%s/%s/%s_%s.png" % [src, id, id, kind], "%s_%s.webp" % [id, kind], 0.72)
		_pack("%s/%s/%s_poster.png" % [src, id, id], "%s_poster.webp" % id, 0.6)
	_pack(src + "/room/room.png", "room.webp", 1.0, false)
	_pack(src + "/room/felt.png", "felt.webp", 0.5, false)
	_pack(src + "/room/btn.png", "btn.webp", 0.5)
	_pack(src + "/room/plate.png", "plate.webp", 0.5)
	# 定稿參考圖(1536x864)拆出來的全畫面圖層 → 1280x720
	_pack(src + "/layers/table.png", "table.webp", 1280.0 / 1536.0)
	# 每位角色坐每個位置一張:layers/layer_<角色>_<座位>.png(座位 1 右家、2 對家、3 左家)
	for id in ["aling", "xiaoqing", "axue", "alan", "abo"]:
		for seat in [1, 2, 3]:
			_pack("%s/layers/layer_%s_%d.png" % [src, id, seat], "layer_%s_%d.webp" % [id, seat], 1280.0 / 1536.0)
	# 左右兩家在桌子圖層前面:手臂以下、落在桌面上的部分挖掉(下半身在桌子底下)
	var table := Image.load_from_file("res://art/tw/table.webp")
	# 阿伯:補畫出來的左前臂(畫面右邊)在參考圖裡藏在後面小桌子後面,切掉,讓房間圖層的小桌、菸灰缸蓋在前面
	if FileAccess.file_exists("res://art/tw/layer_abo_2.webp"):
		var abo := Image.load_from_file("res://art/tw/layer_abo_2.webp")
		abo.convert(Image.FORMAT_RGBA8)
		for y in range(292, abo.get_height()):
			for x in range(718 if y >= 312 else 735, abo.get_width()):
				abo.set_pixel(x, y, Color(0, 0, 0, 0))
		abo.save_webp("res://art/tw/layer_abo_2.webp", true, 0.88)
		print("masked abo")
	for id in ["aling", "xiaoqing", "axue", "alan", "abo"]:
		for seat in [1, 3]:
			_mask_side(table, "layer_%s_%d.webp" % [id, seat])
	quit()


func _mask_side(table: Image, l: String) -> void:
	if not FileAccess.file_exists("res://art/tw/" + l):
		return
	var img := Image.load_from_file("res://art/tw/" + l)
	img.convert(Image.FORMAT_RGBA8)
	for y in range(400, img.get_height()):
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c.a *= 1.0 - table.get_pixel(x, y).a
			img.set_pixel(x, y, c)
	img.save_webp("res://art/tw/" + l, true, 0.88)
	print("masked ", l)
