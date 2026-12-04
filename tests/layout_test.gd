extends SceneTree
## 牌桌擺放檢查:模擬多局,每一步都確認沒有兩張牌互相穿插、也沒有牌超出桌面。
## godot --headless --path . -s res://tests/layout_test.gd

const Game := preload("res://scripts/game.gd")
const AI := preload("res://scripts/ai.gd")
const Table := preload("res://scripts/table.gd")
const Tile := preload("res://scripts/tile3d.gd")

var fails := 0
var checks := 0


func box(t: Transform3D) -> AABB:
	var h := Vector3(Tile.W, Tile.H, Tile.D) / 2
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in 8:
		var c := t * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1))
		lo = lo.min(c)
		hi = hi.max(c)
	return AABB(lo, hi - lo).grow(-0.03)


func check(table: Object, g: Game, where: String) -> void:
	var out: Dictionary = table._layout()
	var keys := out.keys()
	_screen_check(table, out, where)
	var boxes := []
	for k: String in keys:
		boxes.append(box(out[k][1]))
	var edge := Vector2(Table.HALF, Table.HALF) / Table.K
	for i in keys.size():
		var b: AABB = boxes[i]
		checks += 1
		if absf(b.position.x) > edge.x or absf(b.end.x) > edge.x or absf(b.position.z) > edge.y or absf(b.end.z) > edge.y:
			_fail(where, "%s 超出桌面" % keys[i])
		for j in range(i + 1, keys.size()):
			if b.intersects(boxes[j]):
				_fail(where, "%s 與 %s 重疊" % [keys[i], keys[j]])


var kinds := {}


## 同一種錯只記第一次出現的位置。
func _fail(where: String, msg: String) -> void:
	fails += 1
	# 牌的編號換成 #,同類問題歸為一種
	var kind := RegEx.create_from_string("_\\d+").sub(msg, "_#", true)
	if not kinds.has(kind):
		kinds[kind] = true
		printerr("FAIL %s:%s" % [where, msg])


func _init() -> void:
	run()


func run() -> void:
	var table: Control = Table.new()
	root.add_child(table)
	await process_frame
	for s in 30:
		var g := Game.new()
		g.new_game(1, s)
		var ai := AI.new()
		table.g = g
		var steps := 0
		while g.phase != Game.END and steps < 2000:
			steps += 1
			match g.phase:
				Game.DRAW:
					g.draw_tile()
				Game.TURN:
					var a := ai.choose_turn(g, g.current)
					match a.a:
						"win": g.self_win()
						"kong": g.self_kong(a.opt)
						_: g.discard(a.kind)
				Game.CLAIM:
					var ch := {}
					for p in 4:
						var o := g.claim_options(p)
						if not o.is_empty():
							ch[p] = ai.choose_claim(g, p, o)
					g.resolve_claims(ch)
			check(table, g, "局%d步%d" % [s, steps])
	table.queue_free()
	print("layout checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)


## 畫面上的矩形(牌的八個角投影到螢幕)。
func screen_rect(cam: Camera3D, t: Transform3D) -> Rect2:
	var h := Vector3(Tile.W, Tile.H, Tile.D) / 2
	var r := Rect2()
	for i in 8:
		var p := cam.unproject_position(t * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
		r = Rect2(p, Vector2.ZERO) if i == 0 else r.expand(p)
	return r.grow(-2)


## 你的手牌不可以在畫面上擋住你自己的副露或花牌。
func _screen_check(table: Control, out: Dictionary, where: String) -> void:
	var cam: Camera3D = table.cam
	var mine := []
	var other := []
	for k: String in out:
		if k.begins_with("h0_"):
			mine.append(k)
		elif k.begins_with("m0_") or k.begins_with("f0_"):
			other.append(k)
	for a: String in mine:
		var ra := screen_rect(cam, out[a][1])
		for b: String in other:
			checks += 1
			if ra.intersects(screen_rect(cam, out[b][1])):
				_fail(where, "%s 在畫面上擋住 %s" % [a, b])
