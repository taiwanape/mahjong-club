extends SceneTree
## 好感度、存檔、可換素材。godot --headless --path . -s res://tests/cast_test.gd

const Cast := preload("res://scripts/cast.gd")


func check(ok: bool, n: String) -> void:
	print("OK   " if ok else "FAIL ", n)


func _init() -> void:
	var old := FileAccess.get_file_as_string(Cast.SAVE) if FileAccess.file_exists(Cast.SAVE) else ""
	Cast._loaded = true
	Cast.affection = {"mingzhu": 3, "yunfei": 0, "chenglan": 7}
	check(Cast.player_won(-1) == [[1, 1]], "自摸三位各 +1 並解鎖")
	check(Cast.player_won(2) == [] and Cast.affection.yunfei == 3, "放槍者 +2")
	Cast.affection = {"mingzhu": 0, "yunfei": 0, "chenglan": 0}
	Cast._loaded = false
	Cast.load_save()
	check(Cast.affection == {"mingzhu": 4, "yunfei": 3, "chenglan": 8}, "存檔讀回")
	var base := ProjectSettings.globalize_path("res://custom")
	var img := Image.create(200, 300, false, Image.FORMAT_RGB8)
	img.save_png(base + "/mingzhu_1.png")
	Cast._cache.clear()
	check(Cast.outfit(1, 1)[0] is ImageTexture, "讀取 custom 圖片")
	check(Cast.outfit(1, 0)[0] == Cast.SHEETS[1], "未提供時用內建")
	DirAccess.remove_absolute(base + "/mingzhu_1.png")
	check(Cast.voice(1, "pon") == null and Cast.win_video(1) == null, "無配音/影片時略過")
	if old == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Cast.SAVE))
	else:
		FileAccess.open(Cast.SAVE, FileAccess.WRITE).store_string(old)
	quit()
