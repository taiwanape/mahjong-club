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
## 美術:寫實台灣老厝客廳(Codex 繪製)。

const ROSTER := ["aling", "xiaoqing", "axue", "alan", "abo"]
const DEFAULT := ["xiaoqing", "abo", "aling"]
const INFO := {
	"aling": {"name": "阿玲", "title": "檳榔攤的招牌西施", "outfit": "香檳金亮片小洋裝"},
	"xiaoqing": {"name": "小晴", "title": "隔壁的年輕辣媽", "outfit": "背心配牛仔短褲"},
	"axue": {"name": "阿雪", "title": "怕冷的鄰家女孩", "outfit": "露肩粗針織毛衣"},
	"alan": {"name": "阿嵐", "title": "滑雪教練", "outfit": "貼身滑雪排汗衣"},
	"abo": {"name": "阿伯", "title": "巷口的老牌友", "outfit": "吊嘎配藍白拖"},
}
## 牌桌圖的對齊點(圖寬、圖高的比例)和臉高(圖高的比例):[靠桌側身 lean:手腕靠在桌框的點, 正面 front:臉的中心]
const FACE := {
	"aling": [Vector3(0.60, 0.625, 0.165), Vector3(0.5, 0.155, 0.10)],
	"xiaoqing": [Vector3(0.60, 0.537, 0.15), Vector3(0.5, 0.165, 0.10)],
	"axue": [Vector3(0.725, 0.558, 0.167), Vector3(0.5, 0.165, 0.10)],
	"alan": [Vector3(0.725, 0.525, 0.17), Vector3(0.5, 0.155, 0.095)],
	"abo": [Vector3(0.625, 0.575, 0.2), Vector3(0.5, 0.134, 0.12)],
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
	"aling": {
		"start": ["來啦帥哥,今天手氣借我一點。", "檳榔要不要?包葉仔的喔。"],
		"hit": ["欸,你這樣搶阿姐的牌喔?", "討厭啦,被你看到。"], "chow": ["這張我吃了啦。"], "pon": ["碰!"], "kong": ["槓!今天發了。"],
		"win": ["胡啦!錢拿來,阿姐請你喝飲料。", "不好意思囉,自己人也要算錢。"],
		"lose": ["哼,下一把就給你好看。", "你這樣阿姐會生氣喔。"],
		"ending": "她塞給你一包檳榔和一張名片:「明天攤子開到兩點,來找我。」"},
	"xiaoqing": {
		"start": ["小孩睡了,我只有兩個小時喔!", "今天我老公不在,打晚一點也沒關係~"],
		"hit": ["欸~那張我要的啦!", "你很壞耶。"], "chow": ["吃!"], "pon": ["碰碰碰!"], "kong": ["槓!嘿嘿。"],
		"win": ["胡了~奶粉錢有著落了!", "耶!今天贏好多。"],
		"lose": ["嗚,我的零用錢……", "不算不算,再來一把!"],
		"ending": "她收拾牌桌時偷偷靠過來:「下禮拜三,一樣老時間喔。」"},
	"axue": {
		"start": ["好冷喔……坐近一點。", "我第一次跟你打,手下留情?"],
		"hit": ["啊……那張我在等耶。", "你好厲害喔。"], "chow": ["這張……我可以吃嗎?"], "pon": ["碰。"], "kong": ["槓……好像是這樣喊?"],
		"win": ["咦,我胡了?", "運氣好而已啦。"],
		"lose": ["沒關係,跟你打很開心。", "下次教我好不好?"],
		"ending": "她把圍巾繞到你脖子上:「外面冷,下次再來陪我打。」"},
	"alan": {
		"start": ["熱身完了,開打!", "輸的人明天陪我上山。"],
		"hit": ["反應不錯嘛。", "這張被你截了,可惜。"], "chow": ["吃,節奏不能斷。"], "pon": ["碰!"], "kong": ["槓!衝了!"],
		"win": ["胡!這速度你跟不上吧?", "教練不是當假的。"],
		"lose": ["好,我認輸。再一局!", "你比我想的難搞。"],
		"ending": "她把一張纜車票拍在你手上:「下週末,山上見。」"},
	"abo": {
		"start": ["少年仔,來來來,坐。", "今天阿伯手氣旺喔!"],
		"hit": ["幹……這張也要?", "少年仔眼睛很利喔。"], "chow": ["吃啦吃啦。"], "pon": ["碰!"], "kong": ["槓!哈哈哈!"],
		"win": ["胡啦!哈哈,紅包拿來!", "阿伯打幾十年了,你還早!"],
		"lose": ["唉喲,今天是你的。", "這把不算,阿伯剛剛在吃檳榔。"],
		"ending": "阿伯拍拍你的肩膀:「少年仔,常來啦,阿伯請你喝台啤。」"},
}

static var IDS := ["", "xiaoqing", "abo", "aling"]
static var NAMES := ["你", "小晴", "阿伯", "阿玲"]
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
