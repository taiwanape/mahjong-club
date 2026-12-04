extends RefCounted
## 角色資料、好感度存檔、素材載入。
##
## 可換素材(僅桌面版):把檔案放進專案的 custom/(匯出版則為執行檔旁的 custom/):
##   manli_0.png ~ manli_2.png   造型(也可 jpg/webp,建議 2:3 直幅)
##   manli_0_cut.png             去背立繪(牌桌與封面用)
##   manli_pon.mp3               配音(mp3/ogg;鍵值見 LINES,另有 hu、zimo)
##   manli_win.ogv               勝利影片(Ogg Theora)
## 角色代號:manli、ruolan、weian。網頁版與 GitHub 不含 custom/。

const IDS := ["", "manli", "ruolan", "weian"]
const NAMES := ["你", "曼麗", "若蘭", "薇安"]
const TITLES := ["", "駐唱歌手 · 32 歲", "會所老闆 · 38 歲", "爵士舞者 · 34 歲"]
const THRESHOLDS := [0, 3, 8]
const SAVE := "user://club_save.json"
const SHEETS := [null, preload("res://art/manli.webp"), preload("res://art/ruolan.webp"), preload("res://art/weian.webp")]
const CUTS := [null, preload("res://art/manli_cut.webp"), preload("res://art/ruolan_cut.webp"), preload("res://art/weian_cut.webp")]
const FACES := [null, preload("res://art/manli_face.webp"), preload("res://art/ruolan_face.webp"), preload("res://art/weian_face.webp")]
const SEAT_ART := [null, preload("res://art/manli_seat.webp"), preload("res://art/ruolan_seat.webp"), preload("res://art/weian_seat.webp")]
const PLAYER := preload("res://art/portraits.webp")
const OUTFITS := [[], ["酒紅旗袍", "鎏金晚裝", "池畔時光"], ["黑色西裝", "翡翠絲絨", "月夜睡袍"], ["流蘇舞衣", "紫夜禮服", "池畔白衫"]]

## 各情境台詞。unlock 依造型等級取用。
const LINES := {
	"manli": {
		"start": ["今晚,只唱給你聽。", "坐近一點嘛,怕我偷看牌?"],
		"hit": ["咦,你盯上我了?", "哎呀,手滑了。"], "chow": ["這張,我收下囉。"], "pon": ["碰!別眨眼。"], "kong": ["槓!心跳加速了吧?"],
		"win": ["贏了你,要罰你陪我喝一杯。", "我的手氣,跟歌聲一樣好。"],
		"lose": ["哎呀,被你看穿了。", "好吧,這一局算你迷人。"],
		"unlock": ["", "你贏得漂亮,這身晚裝只為你穿。", "散場以後,陪我到池邊吹吹風?"],
		"ending": "燈光暗下來,她把最後一首歌改成了你的名字。"},
	"ruolan": {
		"start": ["在我的場子,規矩由我定。", "讓我看看,你有多少本事。"],
		"hit": ["哦?膽子不小。", "倒是小看你了。"], "chow": ["剛好合我意。"], "pon": ["碰。別大意。"], "kong": ["槓。還跟得上嗎?"],
		"win": ["承讓。下次記得多帶點膽量。", "你分心了,是因為我嗎?"],
		"lose": ["有意思,很久沒人能贏我。", "我開始對你感興趣了。"],
		"unlock": ["", "難得有人值得我換上這件禮服。", "陽台風涼,留下來聊聊?"],
		"ending": "她遞給你一把鑰匙:「會所打烊後,這裡只剩我們。」"},
	"weian": {
		"start": ["準備好跟上我的節奏了嗎?", "輸了可要陪我跳一支舞。"],
		"hit": ["喂!那張還我!", "什麼?你有這手?"], "chow": ["接住了!"], "pon": ["碰!踩到拍子了。"], "kong": ["槓!轉個圈給你看。"],
		"win": ["耶!過來,罰你跳舞。", "你的眼睛,都沒在看牌喔。"],
		"lose": ["可惡,再來一局!", "你今晚,特別會撩人。"],
		"unlock": ["", "這件禮服好看嗎?可以看久一點。", "會游泳嗎?池邊等你。"],
		"ending": "音樂停了,她的手卻沒有放開。「下一支舞,也是你的。」"},
}

static var affection := {"manli": 0, "ruolan": 0, "weian": 0}
static var _cache := {}
static var _loaded := false


static func load_save() -> void:
	if _loaded:
		return
	_loaded = true
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if d is Dictionary:
		for id: String in affection:
			affection[id] = int(d.get(id, 0))


static func save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(affection))


static func level(seat: int) -> int:
	var lv := 0
	for i in THRESHOLDS.size():
		if affection[IDS[seat]] >= THRESHOLDS[i]:
			lv = i
	return lv


## 玩家胡牌:放槍者 +2,自摸則三位各 +1。回傳新解鎖 [[seat, level]]。
static func player_won(loser: int) -> Array:
	var out := []
	for s in range(1, 4):
		var gain := 1 if loser < 0 else (2 if s == loser else 0)
		if gain == 0:
			continue
		var before := level(s)
		affection[IDS[s]] += gain
		if level(s) > before:
			out.append([s, level(s)])
	save()
	return out


static func line(seat: int, key: String) -> String:
	if seat == 0 or not LINES[IDS[seat]].has(key):
		return ""
	return LINES[IDS[seat]][key].pick_random()


# ------------------------------------------------------------ 素材

static func _custom(file: String, exts: Array) -> String:
	if OS.has_feature("web"):
		return ""
	var dir := ProjectSettings.globalize_path("res://custom") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("custom")
	for e: String in exts:
		var p := dir.path_join(file + "." + e)
		if FileAccess.file_exists(p):
			return p
	return ""


## 某造型的全身圖與來源區域 [Texture2D, Rect2]。
static func outfit(seat: int, lv: int) -> Array:
	var key := "o%d%d" % [seat, lv]
	if not _cache.has(key):
		var path := _custom("%s_%d" % [IDS[seat], lv], ["png", "jpg", "webp"])
		var img: Image = Image.load_from_file(path) if path != "" else null
		if img and not img.is_empty():
			_cache[key] = [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, img.get_size())]
		else:
			var t: Texture2D = SHEETS[seat]
			var w := t.get_width() / 3.0
			_cache[key] = [t, Rect2(w * lv + 8, 0, w - 16, t.get_height())]
	return _cache[key]


## 去背立繪 [Texture2D, Rect2]。只換了 outfit 沒換 cut 時仍用內建立繪。
static func cutout(seat: int, lv: int) -> Array:
	var key := "c%d%d" % [seat, lv]
	if not _cache.has(key):
		var path := _custom("%s_%d_cut" % [IDS[seat], lv], ["png", "webp"])
		var img: Image = Image.load_from_file(path) if path != "" else null
		if img and not img.is_empty():
			img.generate_mipmaps()
			_cache[key] = [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, img.get_size())]
		else:
			var t: Texture2D = CUTS[seat]
			var w := t.get_width() / 3.0
			_cache[key] = [t, Rect2(w * lv + 2, 0, w - 4, t.get_height())]
	return _cache[key]


static func draw_cutout(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := cutout(seat, lv)
	ci.draw_texture_rect_region(o[0], rect, o[1], mod)


static func draw_outfit(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := outfit(seat, lv)
	var src: Rect2 = o[1]
	# 置中裁切成目標比例,偏上以保留臉部
	var ratio := rect.size.x / rect.size.y
	if src.size.x / src.size.y > ratio:
		var w := src.size.y * ratio
		src.position.x += (src.size.x - w) / 2
		src.size.x = w
	else:
		src.size.y = src.size.x / ratio
	ci.draw_texture_rect_region(o[0], rect, src, mod)


## 牌桌坐姿 [Texture2D, Rect2]。
static func seat_art(seat: int, lv: int) -> Array:
	var t: Texture2D = SEAT_ART[seat]
	var w := t.get_width() / 3.0
	return [t, Rect2(w * lv, 0, w, t.get_height())]


## 牌桌動態影片:key 為造型等級("0"~"2")或 "act"。custom/{id}_seat_{key}.ogv 可覆蓋。
static func seat_video(seat: int, key: String) -> VideoStream:
	var name := "%s_%s" % [IDS[seat], key]
	var p := _custom(IDS[seat] + "_seat_" + key, ["ogv"])
	if p == "":
		p = "res://video/%s.ogv" % name
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			return null
	var v := VideoStreamTheora.new()
	v.file = p
	return v


## 表情頭像:0 開心、1 驚訝、2 不服。
static func draw_mood(ci: CanvasItem, seat: int, mood: int, rect: Rect2, mod := Color.WHITE) -> void:
	var t: Texture2D = FACES[seat]
	var w := t.get_width() / 3.0
	ci.draw_texture_rect_region(t, rect, Rect2(w * mood + w * 0.16, 2, w * 0.7, w * 0.7), mod)


## 方形頭像。
static func draw_face(ci: CanvasItem, seat: int, rect: Rect2, mod := Color.WHITE) -> void:
	if seat == 0:
		var c := PLAYER.get_size() / 2.0
		ci.draw_texture_rect_region(PLAYER, rect, Rect2(Vector2(4, 4), c - Vector2(8, 8)), mod)
		return
	var t: Texture2D = FACES[seat]
	var w := t.get_width() / 3.0
	ci.draw_texture_rect_region(t, rect, Rect2(w * 0.12, 0, w * 0.76, w * 0.76), mod)


static func voice(seat: int, key: String) -> AudioStream:
	if seat == 0:
		return null
	var name := "%s_%s" % [IDS[seat], key]
	if not _cache.has(name):
		var s: AudioStream = null
		var p := _custom(name, ["mp3", "ogg"])
		if p.ends_with("mp3"):
			s = AudioStreamMP3.load_from_file(p)
		elif p != "":
			s = AudioStreamOggVorbis.load_from_file(p)
		elif ResourceLoader.exists("res://voice/%s.mp3" % name):
			s = load("res://voice/%s.mp3" % name)
		_cache[name] = s
	return _cache[name]


static func win_video(seat: int) -> VideoStream:
	var p := _custom(IDS[seat] + "_win", ["ogv"]) if seat > 0 else ""
	if p == "":
		return null
	var v := VideoStreamTheora.new()
	v.file = p
	return v
