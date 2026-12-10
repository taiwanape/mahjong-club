extends SceneTree
## 選角、好感度、存檔。godot --headless --path . -s res://tests/cast_test.gd

const Cast := preload("res://scripts/cast.gd")


func check(ok: bool, n: String) -> void:
	print("OK   " if ok else "FAIL ", n)


func _init() -> void:
	var old := FileAccess.get_file_as_string(Cast.SAVE) if FileAccess.file_exists(Cast.SAVE) else ""
	Cast._loaded = false
	Cast.load_save()
	check(Cast.affection.size() == Cast.ROSTER.size(), "每位角色都有好感度")
	Cast.choose(["ahu", "lizhang", "azhen"])
	check(Cast.IDS == ["", "ahu", "lizhang", "azhen"] and Cast.NAMES == ["你", "虎師", "里長伯", "阿珍"], "選角後座位與名字")
	for id: String in Cast.ROSTER:
		Cast.affection[id] = 0
	check(Cast.player_won(-1) == [] and Cast.affection.ahu == 1 and Cast.affection.aming == 0, "自摸三位各 +1")
	Cast.player_won(2)
	check(Cast.affection.lizhang == 3, "放槍者 +2")
	Cast.choose(Cast.DEFAULT)
	Cast._loaded = false
	Cast.load_save()
	check(Cast.picks == ["ahu", "lizhang", "azhen"] and Cast.affection.lizhang == 3, "存檔讀回選角與好感度")
	for id: String in Cast.ROSTER:
		for kind in ["stand", "poster"]:
			check(Cast.tex(id, kind) != null, "素材 %s_%s" % [id, kind])
		check(Cast.LINES.has(id) and Cast.INFO.has(id) and Cast.FACE.has(id), "資料 " + id)
	check(Cast.face(1).x == 1.0 - Cast.face(3).x or Cast.IDS[1] != Cast.IDS[3], "右家翻轉")
	check(Cast.win_video(1) == null, "無勝利影片時略過")  # 新版配音尚未錄製,Cast.voice 會回傳 null
	if old == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Cast.SAVE))
	else:
		FileAccess.open(Cast.SAVE, FileAccess.WRITE).store_string(old)
	quit()
