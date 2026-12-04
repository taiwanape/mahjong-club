extends RefCounted
## 角色資料、好感度存檔、素材載入。
##
## 可換素材(僅桌面版):把檔案放進專案的 custom/(匯出版則為執行檔旁的 custom/):
##   mingzhu_0.png、mingzhu_1.png  造型(也可 jpg/webp,建議 2:3 直幅)
##   mingzhu_0_cut.png             去背立繪(封面與特寫用)
##   mingzhu_pon.mp3               配音(mp3/ogg;鍵值見 LINES,另有 hu、zimo)
##   mingzhu_win.ogv               勝利影片(Ogg Theora)
## 角色代號:mingzhu、yunfei、chenglan。網頁版與 GitHub 不含 custom/。
## 角色與牌桌素材來自夜雀麻將(Codex)的頂樓泳池場景。

const IDS := ["", "mingzhu", "yunfei", "chenglan"]
const NAMES := ["你", "明珠", "雲霏", "澄藍"]
const TITLES := ["", "度假村經理", "建築攝影師", "泳池教練"]
const THRESHOLDS := [0, 4]
const SAVE := "user://rooftop_save.json"
const SHEETS := [null, preload("res://art/mingzhu.webp"), preload("res://art/yunfei.webp"), preload("res://art/chenglan.webp")]
const CUTS := [null, preload("res://art/rooftop/mingzhu-poster.webp"), preload("res://art/rooftop/yunfei-poster.webp"), preload("res://art/rooftop/chenglan-poster.webp")]
## 立繪上的臉部範圍(頭像用)
const FACE_RECTS := [Rect2(), Rect2(468, 52, 226, 226), Rect2(352, 96, 222, 222), Rect2(256, 42, 218, 218)]
const PLAYER := preload("res://art/portraits.webp")
const OUTFITS := [[], ["翡翠泳裝", "酒紅裹身裙"], ["珊瑚泳裝", "沙色獵裝"], ["鈷藍泳裝", "海軍藍連身褲"]]

## 各情境台詞。unlock 依造型等級取用。
const LINES := {
	"mingzhu": {
		"start": ["歡迎來頂樓,今天的牌桌我請客。", "陽光正好,慢慢打,不急。"],
		"hit": ["哎呀,被你截走了。", "你眼睛真尖。"], "chow": ["這張,我收下囉。"], "pon": ["碰!別分心喔。"], "kong": ["槓!今天手氣不錯。"],
		"win": ["承讓,晚餐你請?", "度假村的規矩:贏的人說了算。"],
		"lose": ["好吧,這局算你的。", "被你看穿了,真不甘心。"],
		"unlock": ["", "晚上換件衣服,陪我去吃飯吧。"],
		"ending": "夕陽落下,她把房卡放到你手邊:「明天也來?」"},
	"yunfei": {
		"start": ["讓我看看,你打牌的樣子上不上鏡。", "光線剛好,來一局。"],
		"hit": ["喂,那張是我的!", "這角度我沒算到。"], "chow": ["剛好合我意。"], "pon": ["碰!這張我拍下了。"], "kong": ["槓!構圖完美。"],
		"win": ["這一局,值得拍下來。", "快門跟胡牌,都要抓時機。"],
		"lose": ["有意思,再來一局。", "你今天的運氣,很上鏡。"],
		"unlock": ["", "換上工作服,帶你去拍城市的夜景。"],
		"ending": "她把相機遞給你:「這卷底片,只拍了你。」"},
	"chenglan": {
		"start": ["熱身完了,開始吧。", "跟上我的節奏。"],
		"hit": ["反應不錯嘛。", "什麼?你有這手?"], "chow": ["接住了!"], "pon": ["碰!"], "kong": ["槓!再來!"],
		"win": ["贏了!等等陪我游一趟。", "節奏掌握得剛剛好。"],
		"lose": ["可惡,再來一局!", "你比看起來厲害嘛。"],
		"unlock": ["", "下課了,換件衣服陪我散步?"],
		"ending": "池水映著晚霞,她伸出手:「明天早上,一起晨泳。」"},
}

static var affection := {"mingzhu": 0, "yunfei": 0, "chenglan": 0}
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


## 某造型的全身圖與來源區域 [Texture2D, Rect2]。內建圖為左右兩套造型並排。
static func outfit(seat: int, lv: int) -> Array:
	var key := "o%d%d" % [seat, lv]
	if not _cache.has(key):
		var path := _custom("%s_%d" % [IDS[seat], lv], ["png", "jpg", "webp"])
		var img: Image = Image.load_from_file(path) if path != "" else null
		if img and not img.is_empty():
			_cache[key] = [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, img.get_size())]
		else:
			var t: Texture2D = SHEETS[seat]
			var w := t.get_width() / 2.0
			_cache[key] = [t, Rect2(w * lv, 0, w, t.get_height())]
	return _cache[key]


## 去背立繪(桌邊半身) [Texture2D, Rect2]。
static func cutout(seat: int, lv: int) -> Array:
	var key := "c%d%d" % [seat, lv]
	if not _cache.has(key):
		var path := _custom("%s_%d_cut" % [IDS[seat], lv], ["png", "webp"])
		var img: Image = Image.load_from_file(path) if path != "" else null
		if img and not img.is_empty():
			img.generate_mipmaps()
			_cache[key] = [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, img.get_size())]
		else:
			# 用目前造型的坐姿立繪,裁到人物本身(透明邊去掉),跟牌桌上看到的一致
			var t: Texture2D = seat_art(seat, lv)
			var r := Rect2(Vector2.ZERO, t.get_size())
			var im := t.get_image()
			if im:
				if im.is_compressed():
					im.decompress()
				r = Rect2(im.get_used_rect())
			_cache[key] = [t, r]
	return _cache[key]


## 以 rect 的寬為準等比例畫出,上緣對齊。
static func draw_cutout(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := cutout(seat, lv)
	var src: Rect2 = o[1]
	ci.draw_texture_rect_region(o[0], Rect2(rect.position, Vector2(rect.size.x, rect.size.x * src.size.y / src.size.x)), src, mod)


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


## 表情頭像(目前各情緒共用同一張臉)。
static func draw_mood(ci: CanvasItem, seat: int, _mood: int, rect: Rect2, mod := Color.WHITE) -> void:
	draw_face(ci, seat, rect, mod)


## 方形頭像。
static func draw_face(ci: CanvasItem, seat: int, rect: Rect2, mod := Color.WHITE) -> void:
	if seat == 0:
		var c := PLAYER.get_size() / 2.0
		ci.draw_texture_rect_region(PLAYER, rect, Rect2(Vector2(4, 4), c - Vector2(8, 8)), mod)
		return
	ci.draw_texture_rect_region(CUTS[seat], rect, FACE_RECTS[seat], mod)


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


## 牌桌坐姿(已去背,前臂線在圖高 80%)。沒有新圖時先用桌邊半身立繪。
static func seat_art(seat: int, lv: int) -> Texture2D:
	var key := "s%d%d" % [seat, lv]
	if not _cache.has(key):
		var p := "res://art/rooftop/%s_seat_%d.webp" % [IDS[seat], lv]
		_cache[key] = load(p) if ResourceLoader.exists(p) else CUTS[seat]
	return _cache[key]
