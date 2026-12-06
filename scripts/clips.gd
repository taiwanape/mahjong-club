extends RefCounted
## 角色動作影片的載入。
## 影片放在 docs/video/(網站的 video/ 資料夾,不打包進 .pck,太大)。編輯器直接讀檔;網頁版
## 只下載上桌三位的影片,背景依序下載、存到 user://video/ 快取,下載好之前先用靜態坐姿圖。

## 重新生成影片時加一,讓網頁版丟掉舊快取。
const VER := 2
const CACHE := "user://video%d/" % VER

static var _ready := {}      # 名稱 -> VideoStream(null 表示沒有這支)
static var _queue: Array = []
static var _busy := false
static var _current := ""


static func get_clip(name: String) -> VideoStream:
	if _ready.has(name):
		return _ready[name]
	if not OS.has_feature("web"):
		var path := "res://docs/video/%s.ogv" % name
		_ready[name] = _theora(path) if FileAccess.file_exists(path) else null
		return _ready[name]
	var cached := CACHE + "%s.ogv" % name
	if FileAccess.file_exists(cached + ".ok"):
		_ready[name] = _theora(cached)
		return _ready[name]
	return null


## 網頁版:排進下載佇列(重要的放前面)。
static func want(host: Node, names: Array) -> void:
	if not OS.has_feature("web"):
		return
	for n: String in names:
		if not _ready.has(n) and not FileAccess.file_exists(CACHE + "%s.ogv.ok" % n) and not n in _queue and n != _current:
			_queue.append(n)
	_next(host)


static func _next(host: Node) -> void:
	if _busy or _queue.is_empty() or not is_instance_valid(host):
		return
	_busy = true
	var name: String = _queue.pop_front()
	_current = name
	DirAccess.make_dir_recursive_absolute(CACHE)
	var req := HTTPRequest.new()
	var dst := CACHE + "%s.ogv" % name
	req.body_size_limit = 16 << 20
	host.add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var f := FileAccess.open(dst, FileAccess.WRITE) if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0 else null
		if f:
			f.store_buffer(body)
			f.close()
		if f:
			FileAccess.open(dst + ".ok", FileAccess.WRITE).store_8(1)
			_ready[name] = _theora(dst)
		else:
			DirAccess.remove_absolute(dst)
			_ready[name] = null
		_busy = false
		_current = ""
		_next(host))
	var base: String = str(JavaScriptBridge.eval("new URL('video/', location.href).href"))
	if req.request(base + name + ".ogv") != OK:
		req.queue_free()
		_ready[name] = null
		_busy = false
		_current = ""
		_next(host)


static func _theora(path: String) -> VideoStream:
	var v := VideoStreamTheora.new()
	v.file = path
	return v
