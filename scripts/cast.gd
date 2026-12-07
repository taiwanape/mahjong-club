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
## 美術:擬人動物卡通風的柑仔店(Codex 繪製)。

const ROSTER := ["huayi", "ahu", "awang", "tutu", "guibo"]
const DEFAULT := ["awang", "ahu", "huayi"]
const INFO := {
	"huayi": {"name": "花姨", "title": "柑仔店的三花貓老闆娘", "outfit": "紅毛衣配碎花圍裙"},
	"ahu": {"name": "阿狐", "title": "油嘴滑舌的狐狸賭客", "outfit": "白襯衫配酒紅背心"},
	"awang": {"name": "阿旺", "title": "下班的柴犬警察", "outfit": "警察外套配白T"},
	"tutu": {"name": "兔兔", "title": "急性子的郵差小姐", "outfit": "綠色郵差制服"},
	"guibo": {"name": "龜伯", "title": "退休的老校長", "outfit": "毛背心配老花眼鏡"},
}
## 沒有全畫面圖層時,坐姿圖的對齊點(圖寬、圖高的比例)和臉高:[側身 lean, 正面 front]。
## 目前每位角色每個座位都有圖層,這裡只是備用值。
const FACE := {
	"huayi": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"ahu": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"awang": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"tutu": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
	"guibo": [Vector3(0.62, 0.58, 0.17), Vector3(0.5, 0.15, 0.11)],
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
	"huayi": {
		"start": ["來來來,店先關一下,打一圈再說!", "要喝彈珠汽水自己拿,記帳喔。"],
		"hit": ["欸,這張阿姨要的啦!", "你這孩子眼睛真利。"], "chow": ["吃,剛好。"], "pon": ["碰!"], "kong": ["槓!今天生意好。"],
		"win": ["胡啦!今天的帳一筆勾銷。", "阿姨開店幾十年,算盤打很精的。"],
		"lose": ["哎喲,被你賺走了。", "沒關係,明天來買東西補回來。"],
		"ending": "花姨塞給你一包乖乖:「明天再來,阿姨請你吃冰。」"},
	"ahu": {
		"start": ["嘿,新面孔?今晚手下留情喔。", "牌桌如戰場,我先說好了。"],
		"hit": ["嘖,被你截走了。", "你這招我記住了。"], "chow": ["這張我收下囉。"], "pon": ["碰,謝啦。"], "kong": ["槓!運氣站我這邊。"],
		"win": ["胡!早就看穿你了。", "不好意思,狐狸的直覺。"],
		"lose": ["哼,這把讓你的。", "再來一局,我才剛熱身。"],
		"ending": "阿狐把一副撲克牌塞進你口袋:「下次換個玩法,敢不敢?」"},
	"awang": {
		"start": ["下班了,今天不抓人,只打牌!", "汪!我會遵守規則的。"],
		"hit": ["欸,這張我等很久了耶。", "好險好險。"], "chow": ["吃!"], "pon": ["碰!汪!"], "kong": ["槓!尾巴都搖起來了。"],
		"win": ["胡了!汪汪!", "嘿嘿,運氣好啦。"],
		"lose": ["嗚……輸了。", "下次一定贏回來,警察說話算話。"],
		"ending": "阿旺敬了個禮:「夜路小心,我送你到巷口。」"},
	"tutu": {
		"start": ["快快快,我明天一早還要送信!", "今天跳著來的,手氣一定好!"],
		"hit": ["啊!那張是我的!", "你太快了吧!"], "chow": ["吃吃吃!"], "pon": ["碰!"], "kong": ["槓!跳起來!"],
		"win": ["胡了!限時掛號送達!", "耶!兔子跑最快!"],
		"lose": ["哎呀,算錯了啦。", "不算不算,再一把!"],
		"ending": "兔兔遞給你一張明信片:「下次有你的信,我第一個送到!」"},
	"guibo": {
		"start": ["慢慢來,打牌跟做人一樣,不急。", "年輕人,坐。"],
		"hit": ["嗯……這張被你看穿了。", "後生可畏啊。"], "chow": ["吃。"], "pon": ["碰。"], "kong": ["槓……呵呵。"],
		"win": ["胡了。急不得,急不得。", "活到這把年紀,牌桌上沒什麼看不透的。"],
		"lose": ["好,這把是你的,有進步。", "龜兔賽跑,也不是每次都龜贏嘛。"],
		"ending": "龜伯推了推眼鏡:「有空來找我下棋,慢慢教你。」"},
}

static var IDS := ["", "awang", "ahu", "huayi"]
static var NAMES := ["你", "阿旺", "阿狐", "花姨"]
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
