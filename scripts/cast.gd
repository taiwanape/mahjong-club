extends RefCounted
## 角色資料、選角、好感度存檔、素材載入。
##
## 角色池 ROSTER 有五位,開局前挑三位上桌:IDS[1] 右家、IDS[2] 對家、IDS[3] 左家。
## 每位角色的素材(art/tw/):
##   <id>_stand.webp   全身站姿(選角、圖鑑)
##   <id>_side.webp    全身坐姿,側身朝右(左家直接用,右家左右翻轉)
##   <id>_front.webp   全身坐姿,正面(對家)
##   <id>_poster.webp  半身(封面、特寫、頭像)
## 配音:res://voice/<id>_<情境>_<第幾句>.mp3(ElevenLabs);桌面版可放 custom/ 同名檔覆蓋。
## 動作影片:docs/video/<id>_<front|side>_<動作>.ogv(GrokBot,見 scripts/clips.gd)。
## 美術:美式粗線卡通風的台灣巷口熱炒店(Codex 繪製)。

const ROSTER := ["ayun", "aming", "ahu", "azhen", "lizhang"]
const DEFAULT := ["ahu", "aming", "ayun"]
const INFO := {
	"ayun": {"name": "阿雲姐", "title": "熱炒店的老闆娘", "outfit": "大紅花襯衫配玉鐲"},
	"aming": {"name": "阿明", "title": "剛加完班的上班族", "outfit": "捲袖襯衫配鬆開的領帶"},
	"ahu": {"name": "虎師", "title": "掌廚三十年的大廚", "outfit": "白廚師服配脖子上的毛巾"},
	"azhen": {"name": "阿珍", "title": "跑最快的外送員", "outfit": "綠色外送外套配反戴帽"},
	"lizhang": {"name": "里長伯", "title": "這條巷子的老里長", "outfit": "短袖 Polo 衫配藍白拖"},
}
## 沒有全畫面圖層時,坐姿圖的對齊點(圖寬、圖高的比例)和臉高:[側身 lean, 正面 front]。
## 目前每位角色每個座位都有圖層,這裡只是備用值。
const FACE := {
	"ayun": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"aming": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"ahu": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"azhen": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"lizhang": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
}
const THRESHOLDS := [0]
const SAVE := "user://tw_save.json"
const PLAYER := preload("res://art/portraits.webp")
const Clips := preload("res://scripts/clips.gd")
const ACTIONS := ["idle", "discard", "pon", "chow", "kong", "win", "zimo", "lose"]
## 牌桌上的位置:1 右邊、2 對面、3 左邊。左右兩家是側身朝向桌子中間的坐姿。
const SIDE := [false, true, false, true]

## 各情境台詞。
const LINES := {
	"ayun": {
		"start": ["打烊了打烊了,來來來,開桌!", "輸的人明天幫我洗鍋子喔!"],
		"hit": ["哎唷,這張阿姐要啦!", "少年仔,你這張丟得好!"], "chow": ["吃!"], "pon": ["碰!"], "kong": ["槓!今天生意好手氣也好!"],
		"win": ["胡啦!三杯雞再加一盤!", "哈哈,阿姐打牌比炒菜還快!"],
		"lose": ["哎呀,被你偷吃步!", "好啦好啦,啤酒算我的。"],
		"ending": "阿雲姐把一盤炒螺肉推到你面前:「明天再來,阿姐請你。」"},
	"aming": {
		"start": ["加班到現在……打一圈就好,真的。", "老闆在群組叫我,先假裝沒看到。"],
		"hit": ["欸?這張我真的要!", "拜託不要是我……"], "chow": ["吃、吃一下。"], "pon": ["碰!"], "kong": ["槓!今天終於轉運了嗎!"],
		"win": ["胡、胡了?我胡了!", "加班費賺回來了!"],
		"lose": ["果然……今天就是這種日子。", "我還是回去改簡報好了……"],
		"ending": "阿明鬆了鬆領帶:「下次週五再約,我一定準時下班。」"},
	"ahu": {
		"start": ["火關了,手也洗了,來吧。", "我炒菜三十年,看牌也是看火候。"],
		"hit": ["嘿,這張剛好起鍋。", "你這牌,火候不夠。"], "chow": ["吃。"], "pon": ["碰!"], "kong": ["槓!大火快炒!"],
		"win": ["胡!這盤剛好上桌。", "看吧,火候到了就是這樣。"],
		"lose": ["嘖,這鍋燒焦了。", "行,這把讓你。"],
		"ending": "虎師把毛巾甩上肩:「明天來,招牌鹹酥雞算你的。」"},
	"azhen": {
		"start": ["最後一單送完,換我上桌!", "我騎車快,摸牌更快喔。"],
		"hit": ["欸那張!我的我的!", "準時送達,謝啦!"], "chow": ["吃!"], "pon": ["碰!"], "kong": ["槓!超車!"],
		"win": ["胡啦!今天五星好評!", "比送單還簡單!"],
		"lose": ["靠北,被你截胡。", "好啦,下次我騎回來。"],
		"ending": "阿珍把安全帽丟給你:「下次載你去吃宵夜,我帶路!」"},
	"lizhang": {
		"start": ["呵呵,里長伯來陪你們年輕人打幾圈。", "選舉還早,今天先打牌。"],
		"hit": ["喔喔,這張里長伯收了。", "少年的,你太老實了啦。"], "chow": ["吃。"], "pon": ["碰!"], "kong": ["槓!呵呵呵!"],
		"win": ["胡啦!這攤里長請!", "打了五十年牌,這種我看多了。"],
		"lose": ["哎呀,老了老了。", "好,這把算你的,有前途。"],
		"ending": "里長伯拍拍你的肩:「下禮拜里民活動,記得來幫忙喔!」"},
}

static var IDS := ["", "ahu", "aming", "ayun"]
static var NAMES := ["你", "虎師", "阿明", "阿雲姐"]
static var affection := {}
static var picks: Array = DEFAULT.duplicate()
static var _cache := {}
static var _loaded := false


## 選定上桌的三位:順序為 [右家, 對家, 左家]。
static func choose(ids: Array) -> void:
	picks = ids.duplicate()
	IDS = [""] + picks
	NAMES = ["你"]
	for id: String in picks:
		NAMES.append(INFO[id].name)


static func load_save() -> void:
	if _loaded:
		return
	_loaded = true
	for id: String in ROSTER:
		affection[id] = 0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	var p: Array = DEFAULT
	if d is Dictionary:
		for id: String in ROSTER:
			affection[id] = int(d.get("love", {}).get(id, 0))
		var saved: Variant = d.get("picks")
		if saved is Array and saved.size() == 3 and saved.all(func(x: Variant) -> bool: return x in ROSTER):
			p = saved
	choose(p)


static func save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"love": affection, "picks": picks}))


static func level(_seat: int) -> int:
	return 0


## 玩家胡牌:放槍者 +2,自摸則三位各 +1。回傳新解鎖 [[seat, level]](目前每人一套造型,不會解鎖)。
static func player_won(loser: int) -> Array:
	for s in range(1, 4):
		var gain := 1 if loser < 0 else (2 if s == loser else 0)
		affection[IDS[s]] += gain
	save()
	return []


## 隨機挑一句台詞:回傳 [文字, 第幾句](配音檔對應 <id>_<key>_<第幾句>.mp3)。
static func line(seat: int, key: String) -> Array:
	if seat == 0 or not LINES[IDS[seat]].has(key):
		return ["", 0]
	var arr: Array = LINES[IDS[seat]][key]
	var i := randi() % arr.size()
	return [arr[i], i]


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


static func tex(id: String, kind: String) -> Texture2D:
	var key := id + "_" + kind
	if not _cache.has(key):
		_cache[key] = load("res://art/tw/%s.webp" % key)
	return _cache[key]


## 圖片實際有內容的範圍(去掉透明邊)。
static func used(t: Texture2D) -> Rect2:
	var key := "u%d" % t.get_rid().get_id()
	if not _cache.has(key):
		var im := t.get_image()
		if im == null:
			_cache[key] = Rect2(Vector2.ZERO, t.get_size())
		else:
			if im.is_compressed():
				im.decompress()
			_cache[key] = Rect2(im.get_used_rect())
	return _cache[key]


## 全身站姿,等比例放進 rect(置中、底部對齊、不裁切)。
static func draw_stand(ci: CanvasItem, id: String, rect: Rect2, mod := Color.WHITE) -> void:
	var t := tex(id, "stand")
	var src := used(t)
	var k := minf(rect.size.x / src.size.x, rect.size.y / src.size.y)
	var sz := src.size * k
	ci.draw_texture_rect_region(t, Rect2(rect.position + Vector2((rect.size.x - sz.x) / 2, rect.size.y - sz.y), sz), src, mod)


## 半身像 [Texture2D, Rect2]:封面、特寫、胡牌畫面。
static func cutout(seat: int, _lv := 0) -> Array:
	var t := tex(IDS[seat], "poster")
	return [t, used(t)]


## 以 rect 的寬為準等比例畫出,上緣對齊。
static func draw_cutout(ci: CanvasItem, seat: int, lv: int, rect: Rect2, mod := Color.WHITE) -> void:
	var o := cutout(seat, lv)
	var src: Rect2 = o[1]
	ci.draw_texture_rect_region(o[0], Rect2(rect.position, Vector2(rect.size.x, rect.size.x * src.size.y / src.size.x)), src, mod)


## 表情頭像(目前各情緒共用同一張臉)。
static func draw_mood(ci: CanvasItem, seat: int, _mood: int, rect: Rect2, mod := Color.WHITE) -> void:
	draw_face(ci, seat, rect, mod)


## 半身像上的臉:取內容上方置中的正方形。
static func face_rect(id: String) -> Rect2:
	var t := tex(id, "poster")
	var u := used(t)
	var w := u.size.x * 0.42
	return Rect2(u.position.x + (u.size.x - w) / 2, u.position.y + u.size.y * 0.02, w, w)


## 方形頭像。
static func draw_face(ci: CanvasItem, seat: int, rect: Rect2, mod := Color.WHITE) -> void:
	if seat == 0:
		var c := PLAYER.get_size() / 2.0
		ci.draw_texture_rect_region(PLAYER, rect, Rect2(Vector2(4, 4), c - Vector2(8, 8)), mod)
		return
	draw_face_id(ci, IDS[seat], rect, mod)


static func draw_face_id(ci: CanvasItem, id: String, rect: Rect2, mod := Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex(id, "poster"), rect, face_rect(id), mod)


static func voice(seat: int, key: String, i := 0) -> AudioStream:
	if seat == 0:
		return null
	var name := "%s_%s_%d" % [IDS[seat], key, i]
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


## 牌桌動作影片(GrokBot 生成,洋紅背景,播放時在著色器裡去背)。
## 檔名 <id>_<front|side>_<動作>;動作:idle、discard、chow、pon、kong、win、zimo、lose。
## 沒有這支就回傳 null(會改用靜態坐姿圖)。
static func clip(seat: int, key: String) -> VideoStream:
	return Clips.get_clip(clip_name(seat, key))


static func clip_name(seat: int, key: String) -> String:
	return "%s_%s_%s" % [IDS[seat], seat_view(seat), key]


static func seat_view(seat: int) -> String:
	if layer(seat):
		return "seat%d" % seat
	return "front" if seat == 2 else "lean"


## 定稿參考圖拆出來、這位角色坐這個位置的全畫面圖層(1280x720 對齊);沒有就 null。
static func layer(seat: int) -> Texture2D:
	var path := "res://art/tw/layer_%s_%d.webp" % [IDS[seat], seat]
	return load(path) if ResourceLoader.exists(path) else null


## 牌桌坐姿(已去背)。對家用正面;左右兩家用側身(右家左右翻轉)。
static func seat_art(seat: int, _lv := 0) -> Texture2D:
	var l := layer(seat)
	return l if l else tex(IDS[seat], seat_view(seat))


## 牌桌圖上臉的位置與大小(已考慮右家翻轉)。
static func face(seat: int) -> Vector3:
	var f: Vector3 = FACE[IDS[seat]][1 if seat == 2 else 0]
	return Vector3(1.0 - f.x, f.y, f.z) if seat == 1 else f
