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
	var boxes := []
	for k: String in keys:
		boxes.append(box(out[k][1]))
	var edge := Vector2(3.62, 3.12) / Table.K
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
	var table: Object = Table.new()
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
	table.free()
	print("layout checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)
