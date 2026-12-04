extends RefCounted
## 角色資料、好感度存檔、素材載入。
##
## 可換素材(僅桌面版):把檔案放進專案的 custom/(匯出版則為執行檔旁的 custom/):
##   yijun_0.png、yijun_1.png      造型(也可 jpg/webp,建議 2:3 直幅)
##   yijun_0_cut.png               去背立繪(封面與特寫用)
##   yijun_pon.mp3                 配音(mp3/ogg;鍵值見 LINES,另有 hu、zimo)
##   yijun_win.ogv                 勝利影片(Ogg Theora)
## 角色代號:yijun(右家)、yating(對家)、xiaoqing(左家)。網頁版與 GitHub 不含 custom/。
## 美術:午後客廳、3D 動畫風格(Codex 繪製),素材在 art/home/。

const IDS := ["", "yijun", "yating", "xiaoqing"]
const NAMES := ["你", "怡君", "雅婷", "小晴"]
const TITLES := ["", "花藝老師", "樓上的律師鄰居", "巷口烘焙店老闆"]
const THRESHOLDS := [0, 4]
const SAVE := "user://home_save.json"
const POSTERS := [null, preload("res://art/home/yijun_poster.webp"), preload("res://art/home/yating_poster.webp"), preload("res://art/home/xiaoqing_poster.webp")]
## 頭像上的臉部範圍(海報圖 614x614 的像素)
const FACE_RECTS := [Rect2(), Rect2(169, 102, 276, 276), Rect2(169, 96, 276, 276), Rect2(169, 102, 276, 276)]
const PLAYER := preload("res://art/portraits.webp")
const OUTFITS := [[], ["粉色蝴蝶結襯衫", "翠綠改良旗袍"], ["丁香針織衫", "黑色晚禮服"], ["米白開襟毛衣", "週末牛仔裙"]]
## 牌桌上的位置:1 右邊、2 對面、3 左邊。左右兩家是側身朝向桌子中間的坐姿。
const SIDE := [false, true, false, true]

## 各情境台詞。unlock 依造型等級取用。
const LINES := {
	"yijun": {
		"start": ["花剛插好,先來打一圈。", "今天的茶是我帶的,慢慢喝、慢慢打。"],
		"hit": ["哎呀,被你截走了。", "你眼睛真尖。"], "chow": ["這張,我收下囉。"], "pon": ["碰!別分心喔。"], "kong": ["槓!今天手氣不錯。"],
		"win": ["承讓,下次換你請喝茶?", "花要修剪,牌也要算準。"],
		"lose": ["好吧,這局算你的。", "被你看穿了,真不甘心。"],
		"unlock": ["", "晚上有個展覽,穿這件陪我去?"],
		"ending": "她把一束剛綁好的花放到你手上:「下週末,還來嗎?」"},
	"yating": {
		"start": ["下班了,今天不談公事。", "牌桌上,證據會說話。"],
		"hit": ["喂,那張是我的!", "這步我沒算到。"], "chow": ["剛好合我意。"], "pon": ["碰!異議駁回。"], "kong": ["槓!結案。"],
		"win": ["本席宣判:這局我贏。", "細節決定一切。"],
		"lose": ["有意思,再來一局。", "你比我想的難纏。"],
		"unlock": ["", "難得打扮一次,陪我去吃頓好的。"],
		"ending": "她遞來一張名片,背面寫著電話:「有事找我,沒事也可以。」"},
	"xiaoqing": {
		"start": ["我烤了蛋塔,邊吃邊打!", "今天一定要贏一次!"],
		"hit": ["反應不錯嘛。", "什麼?你有這手?"], "chow": ["接住了!"], "pon": ["碰!"], "kong": ["槓!再來!"],
		"win": ["贏了!蛋塔歸我~", "嘿嘿,運氣也是實力。"],
		"lose": ["可惡,再來一局!", "下次我要贏回來。"],
		"unlock": ["", "今天店休,一起去市集逛逛?"],
		"ending": "她把一盒還溫熱的蛋塔塞給你:「明天也要來喔。」"},
}

static var affection := {"yijun": 0, "yating": 0, "xiaoqing": 0}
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


static func _load_custom(path: String) -> Array:
	var img: Image = Image.load_from_file(path) if path != "" else null
	if img and not img.is_empty():
		img.generate_mipmaps()
		return [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, img.get_size())]
	return []


## 圖片實際有內容的範圍(去掉透明邊)。
static func _used(t: Texture2D) -> Rect2:
	var im := t.get_image()
	if im == null:
		return Rect2(Vector2.ZERO, t.get_size())
	if im.is_compressed():
		im.decompress()
	return Rect2(im.get_used_rect())


## 某造型的全身坐姿 [Texture2D, Rect2](圖鑑、解鎖畫面)。
static func outfit(seat: int, lv: int) -> Array:
	var key := "o%d%d" % [seat, lv]
	if not _cache.has(key):
		var o := _load_custom(_custom("%s_%d" % [IDS[seat], lv], ["png", "jpg", "webp"]))
		if o.is_empty():
			var t := seat_art(seat, lv)
			o = [t, _used(t)]
		_cache[key] = o
	return _cache[key]


## 去背半身立繪(正面) [Texture2D, Rect2]:封面、特寫、胡牌畫面。
static func cutout(seat: int, lv: int) -> Array:
	var key := "c%d%d" % [seat, lv]
	if not _cache.has(key):
		var o := _load_custom(_custom("%s_%d_cut" % [IDS[seat], lv], ["png", "webp"]))
		if o.is_empty():
			o = [POSTERS[seat], _used(POSTERS[seat])]
		_cache[key] = o
	return _cache[key]


## 以 rect 的寬為準等比例畫出,上緣對齊。
static func draw_cutout(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := cutout(seat, lv)
	var src: Rect2 = o[1]
	ci.draw_texture_rect_region(o[0], Rect2(rect.position, Vector2(rect.size.x, rect.size.x * src.size.y / src.size.x)), src, mod)


## 等比例放進 rect(置中、不裁切)。
static func draw_outfit(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := outfit(seat, lv)
	var src: Rect2 = o[1]
	var k := minf(rect.size.x / src.size.x, rect.size.y / src.size.y)
	var sz := src.size * k
	ci.draw_texture_rect_region(o[0], Rect2(rect.position + Vector2((rect.size.x - sz.x) / 2, rect.size.y - sz.y), sz), src, mod)


## 表情頭像(目前各情緒共用同一張臉)。
static func draw_mood(ci: CanvasItem, seat: int, _mood: int, rect: Rect2, mod := Color.WHITE) -> void:
	draw_face(ci, seat, rect, mod)


## 方形頭像。
static func draw_face(ci: CanvasItem, seat: int, rect: Rect2, mod := Color.WHITE) -> void:
	if seat == 0:
		var c := PLAYER.get_size() / 2.0
		ci.draw_texture_rect_region(PLAYER, rect, Rect2(Vector2(4, 4), c - Vector2(8, 8)), mod)
		return
	ci.draw_texture_rect_region(POSTERS[seat], rect, FACE_RECTS[seat], mod)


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


## 牌桌坐姿(已去背)。對家是正面;左右兩家側身朝向桌子中間。
static func seat_art(seat: int, lv: int) -> Texture2D:
	var key := "s%d%d" % [seat, lv]
	if not _cache.has(key):
		var p := "res://art/home/%s_seat_%d.webp" % [IDS[seat], lv]
		_cache[key] = load(p) if ResourceLoader.exists(p) else load("res://art/home/%s_seat_0.webp" % IDS[seat])
	return _cache[key]
